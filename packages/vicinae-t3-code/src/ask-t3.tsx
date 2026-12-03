import {
  Action,
  ActionPanel,
  Detail,
  Form,
  Icon,
  type LaunchProps,
  LocalStorage,
  Toast,
  getPreferenceValues,
  open,
  showToast,
  useNavigation,
} from "@vicinae/api";
import { useEffect, useState } from "react";
import { z } from "zod";
import { loadModelChoices, parseModelKey, type ModelChoice } from "./models";
import {
  errorMessage,
  sendMessage,
  startThread,
  threadDeepLink,
  threadTitle,
  type RunResult,
} from "./t3-cli";

const PRESET_STORAGE_KEY = "last-preset";

const Preset = z.object({
  project: z.string(),
  modelKey: z.string(),
  openInT3: z.boolean(),
});
type Preset = z.infer<typeof Preset>;

const AskValues = Preset.extend({
  project: z.string().trim().min(1, "Type a project folder."),
  question: z.string().trim().min(1, "Type a question first."),
});
const FollowUpValues = z.object({
  question: z.string().trim().min(1, "Type a follow-up first."),
});

type Setup = { models: ModelChoice[]; preset: Preset };

const readStoredPreset = async (): Promise<Partial<Preset>> => {
  try {
    const raw = await LocalStorage.getItem<string>(PRESET_STORAGE_KEY);
    return raw ? Preset.partial().parse(JSON.parse(raw)) : {};
  } catch {
    return {};
  }
};

/** Last choice first, then the scratch project and a fast model. */
const loadSetup = async (): Promise<Setup> => {
  const preferences = getPreferenceValues<Preferences>();
  const [{ choices, t3Default }, stored] = await Promise.all([
    loadModelChoices(),
    readStoredPreset(),
  ]);
  const hasModel = (key: string | undefined) => choices.some((choice) => choice.key === key);
  return {
    models: choices,
    preset: {
      project: stored.project || preferences.scratchFolder?.trim() || "~/.t3/scratch",
      modelKey:
        [stored.modelKey, preferences.defaultModel?.trim(), t3Default].find(hasModel) ??
        choices[0]?.key ??
        "",
      openInT3: stored.openInT3 ?? false,
    },
  };
};

type AnswerRequest =
  | { kind: "new"; project: string; prompt: string; modelKey: string; openInT3: boolean }
  | { kind: "follow-up"; threadId: string; prompt: string };

type AnswerState =
  | { phase: "running" }
  | { phase: "done"; result: RunResult; openedInT3: boolean }
  | { phase: "error"; error: unknown };

const quote = (text: string) =>
  text
    .split("\n")
    .map((line) => `> ${line}`)
    .join("\n");

const answerMarkdown = (input: { prompt: string; state: AnswerState }) => {
  const question = quote(input.prompt);
  if (input.state.phase === "running") return `${question}\n\n_Waiting for T3 Code…_`;
  if (input.state.phase === "error") {
    return `${question}\n\n**Error:** ${errorMessage(input.state.error)}`;
  }
  const result = input.state.result;
  if (input.state.openedInT3) return `${question}\n\n_Sent and opened in T3 Code._`;
  if (result.status === "waiting") {
    return `${question}\n\n**Waiting for input.** Open the thread in T3 Code to answer.`;
  }
  if (result.status !== "completed") {
    return `${question}\n\n**Run ${result.status ?? "failed"}:** ${result.error ?? "no reason given."}`;
  }
  return `${question}\n\n${result.reply?.trim() || "_No answer text._"}`;
};

const openThread = (threadId: string) =>
  threadDeepLink(threadId)
    .then((link) => open(link))
    .catch((error: unknown) =>
      showToast({
        style: Toast.Style.Failure,
        title: "Could not open T3 Code",
        message: errorMessage(error),
      }),
    );

/** Runs the CLI once and renders the reply. Leaving the view stops waiting, not the run. */
const AnswerView = (props: { request: AnswerRequest }) => {
  const { push } = useNavigation();
  const [state, setState] = useState<AnswerState>({ phase: "running" });

  useEffect(() => {
    const controller = new AbortController();
    const run = async () => {
      if (props.request.kind === "follow-up") {
        const result = await sendMessage({
          threadId: props.request.threadId,
          message: props.request.prompt,
          signal: controller.signal,
        });
        return { result, openedInT3: false };
      }
      const selection = parseModelKey(props.request.modelKey);
      // Reading the answer in T3 needs no wait; otherwise block until the run ends.
      const result = await startThread({
        project: props.request.project,
        message: props.request.prompt,
        title: threadTitle({
          prefix: getPreferenceValues<Preferences>().titlePrefix ?? "",
          message: props.request.prompt,
        }),
        provider: selection?.instanceId,
        model: selection?.model,
        effort: getPreferenceValues<Preferences>().effort || undefined,
        wait: !props.request.openInT3,
        signal: controller.signal,
      });
      if (props.request.openInT3) await openThread(result.threadId);
      return { result, openedInT3: props.request.openInT3 };
    };
    run()
      .then((done) => {
        if (!controller.signal.aborted) setState({ phase: "done", ...done });
      })
      .catch((error: unknown) => {
        if (!controller.signal.aborted) setState({ phase: "error", error });
      });
    return () => controller.abort();
  }, []);

  const result = state.phase === "done" ? state.result : undefined;
  const reply = result?.status === "completed" ? result.reply?.trim() : undefined;

  return (
    <Detail
      navigationTitle="Ask T3"
      isLoading={state.phase === "running"}
      markdown={answerMarkdown({ prompt: props.request.prompt, state })}
      actions={
        <ActionPanel>
          {reply ? <Action.CopyToClipboard title="Copy Answer" content={reply} /> : null}
          {result ? (
            <Action
              title="Open in T3 Code"
              icon={Icon.ArrowRight}
              shortcut={{ modifiers: ["ctrl"], key: "o" }}
              onAction={() => openThread(result.threadId)}
            />
          ) : null}
          {result ? (
            <Action
              title="Ask a Follow-up"
              icon={Icon.SpeechBubble}
              shortcut={{ modifiers: ["ctrl"], key: "f" }}
              onAction={() => push(<FollowUpForm threadId={result.threadId} />)}
            />
          ) : null}
        </ActionPanel>
      }
    />
  );
};

const FollowUpForm = (props: { threadId: string }) => {
  const { push } = useNavigation();
  return (
    <Form
      navigationTitle="Ask a Follow-up"
      actions={
        <ActionPanel>
          <Action.SubmitForm
            title="Send Follow-up"
            onSubmit={(values) => {
              const parsed = FollowUpValues.safeParse(values);
              if (!parsed.success) {
                void showToast({
                  style: Toast.Style.Failure,
                  title: parsed.error.issues[0]?.message ?? "Invalid input",
                });
                return false;
              }
              push(
                <AnswerView
                  request={{
                    kind: "follow-up",
                    threadId: props.threadId,
                    prompt: parsed.data.question,
                  }}
                />,
              );
            }}
          />
        </ActionPanel>
      }
    >
      <Form.TextArea id="question" title="Follow-up" placeholder="Ask more in the same thread" />
    </Form>
  );
};

const AskForm = (props: { setup: Setup }) => {
  const { push } = useNavigation();

  const submit = async (values: Form.Values) => {
    const parsed = AskValues.safeParse(values);
    if (!parsed.success) {
      await showToast({
        style: Toast.Style.Failure,
        title: parsed.error.issues[0]?.message ?? "Invalid input",
      });
      return false;
    }
    const preset: Preset = {
      project: parsed.data.project,
      modelKey: parsed.data.modelKey,
      openInT3: parsed.data.openInT3,
    };
    await LocalStorage.setItem(PRESET_STORAGE_KEY, JSON.stringify(preset)).catch(() => undefined);
    push(<AnswerView request={{ kind: "new", prompt: parsed.data.question, ...preset }} />);
  };

  return (
    <Form
      navigationTitle="Ask T3"
      actions={
        <ActionPanel>
          <Action.SubmitForm title="Ask T3" onSubmit={submit} />
        </ActionPanel>
      }
    >
      <Form.TextArea id="question" title="Question" placeholder="Ask T3 Code anything" />
      <Form.TextField
        id="project"
        title="Project"
        placeholder="~/.t3/scratch"
        defaultValue={props.setup.preset.project}
      />
      <Form.Dropdown id="modelKey" title="Model" defaultValue={props.setup.preset.modelKey}>
        {props.setup.models.map((choice) => (
          <Form.Dropdown.Item
            key={choice.key}
            value={choice.key}
            title={choice.label}
            icon={choice.favorite ? Icon.Star : undefined}
          />
        ))}
      </Form.Dropdown>
      <Form.Checkbox
        id="openInT3"
        label="Open in T3 after sending"
        defaultValue={props.setup.preset.openInT3}
      />
      <Form.Description
        title="Permissions"
        text="New threads use the project's default permission mode, set in T3 Code."
      />
    </Form>
  );
};

/** A question typed in the root search (the argument, or the fallback text) is asked
 * right away with the last preset; without one, the form opens. */
const AskT3 = (props: LaunchProps<{ arguments: Arguments.AskT3 }>) => {
  const question = (props.arguments?.question || props.fallbackText || "").trim();
  const [setup, setSetup] = useState<Setup>();

  useEffect(() => {
    let cancelled = false;
    void loadSetup().then((loaded) => {
      if (!cancelled) setSetup(loaded);
    });
    return () => {
      cancelled = true;
    };
  }, []);

  if (!setup)
    return question ? (
      <Detail isLoading markdown="" />
    ) : (
      <Form isLoading navigationTitle="Ask T3" />
    );
  if (!question) return <AskForm setup={setup} />;
  return <AnswerView request={{ kind: "new", prompt: question, ...setup.preset }} />;
};

export default AskT3;
