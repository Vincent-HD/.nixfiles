import { execFile } from "node:child_process";
import { access, readFile } from "node:fs/promises";
import { constants } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
import { getPreferenceValues } from "@vicinae/api";
import { z } from "zod";

/** Every T3 call goes through the `t3` CLI. It signs in to the running server as the
 * machine's owner, so the extension needs no token, origin or protocol handling. */

export const RUNTIME_DIR = join(homedir(), ".t3", "userdata");
// The desktop app writes this shim; it runs the CLI bundled with the installed app.
const DESKTOP_CLI_SHIM = join(homedir(), ".t3", "bin", "t3");

export const expandHome = (path: string) =>
  path === "~" || path.startsWith("~/") ? join(homedir(), path.slice(1)) : path;

export const errorMessage = (error: unknown) =>
  error instanceof Error ? error.message : String(error);

const isExecutable = (path: string) =>
  access(path, constants.X_OK).then(
    () => true,
    () => false,
  );

/** The preference wins, then the desktop app's shim, then whatever `t3` is on PATH. */
const resolveCli = async () => {
  const configured = getPreferenceValues<Preferences>().cliPath?.trim();
  if (configured) return expandHome(configured);
  return (await isExecutable(DESKTOP_CLI_SHIM)) ? DESKTOP_CLI_SHIM : "t3";
};

const RunResult = z.object({
  threadId: z.string(),
  runId: z.string().nullable(),
  status: z.string().optional(),
  reply: z.string().nullable().optional(),
  error: z.string().nullable().optional(),
});
export type RunResult = z.infer<typeof RunResult>;

/** `--json` prints the result on stdout even when the run fails (exit 1) or waits for
 * an answer (exit 2); without it, the one-line reason is on stderr. */
const runCli = async (input: {
  args: string[];
  message: string;
  signal: AbortSignal;
}): Promise<RunResult> => {
  const cli = await resolveCli();
  return new Promise((resolve, reject) => {
    const child = execFile(
      cli,
      input.args,
      { signal: input.signal, maxBuffer: 32 * 1024 * 1024, cwd: homedir() },
      (error, stdout, stderr) => {
        const lastLine = stdout.trim().split("\n").at(-1) ?? "";
        const parsed = z
          .string()
          .transform((line, context) => {
            try {
              return JSON.parse(line);
            } catch {
              context.addIssue({ code: "custom", message: "not JSON" });
              return z.NEVER;
            }
          })
          .pipe(RunResult)
          .safeParse(lastLine);
        if (parsed.success) {
          resolve(parsed.data);
          return;
        }
        if (error && "code" in error && error.code === "ENOENT") {
          reject(
            new Error(
              `Cannot find the t3 CLI (${cli}). Open T3 Code once, or set the T3 CLI Path preference.`,
            ),
          );
          return;
        }
        reject(new Error(stderr.trim() || errorMessage(error) || "The t3 CLI printed no result."));
      },
    );
    child.stdin?.end(input.message);
  });
};

// The server shortens longer titles anyway; cutting here keeps the prefix visible.
const TITLE_MAX_CHARS = 80;

/** A fixed, prefixed title so every Ask T3 thread is easy to find and clean up. A
 * generated title would replace it, so none is requested. */
export const threadTitle = (input: { prefix: string; message: string }) => {
  const firstLine = input.message.trim().split("\n")[0]?.trim() || "Quick question";
  const title = [input.prefix.trim(), firstLine].filter(Boolean).join(" ");
  return title.length <= TITLE_MAX_CHARS
    ? title
    : `${title.slice(0, TITLE_MAX_CHARS - 1).trimEnd()}…`;
};

/** Starts a thread; with `wait`, blocks until the run ends and returns the reply. */
export const startThread = (input: {
  project: string;
  message: string;
  title: string;
  provider?: string;
  model?: string;
  wait: boolean;
  signal: AbortSignal;
}) =>
  runCli({
    message: input.message,
    signal: input.signal,
    args: [
      "thread",
      "start",
      expandHome(input.project),
      "-",
      "--title",
      input.title,
      ...(input.provider && input.model
        ? ["--provider", input.provider, "--model", input.model]
        : []),
      ...(input.wait ? ["--wait"] : []),
      "--json",
    ],
  });

/** Sends a follow-up; a busy thread takes it as its next turn. */
export const sendMessage = (input: { threadId: string; message: string; signal: AbortSignal }) =>
  runCli({
    message: input.message,
    signal: input.signal,
    args: ["thread", "send", input.threadId, "-", "--wait", "--json"],
  });

/** The desktop app handles t3code:// links; the environment id is the local server's. */
export const threadDeepLink = async (threadId: string) => {
  const environmentId = (await readFile(join(RUNTIME_DIR, "environment-id"), "utf8")).trim();
  return `t3code://threads/${encodeURIComponent(environmentId)}/${encodeURIComponent(threadId)}`;
};
