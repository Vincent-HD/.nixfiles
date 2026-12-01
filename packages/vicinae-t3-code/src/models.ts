import { readFile } from "node:fs/promises";
import { join } from "node:path";
import { z } from "zod";
import { RUNTIME_DIR } from "./t3-cli";

export type ModelSelection = { instanceId: string; model: string };

/** Provider names and models come from T3's own files, read-only, so the picker never
 * carries a model list of its own. */

const Settings = z.object({
  providerInstances: z
    .record(
      z.string(),
      z.object({
        driver: z.string().nullish(),
        displayName: z.string().nullish(),
        enabled: z.boolean().nullish(),
        config: z.object({ customModels: z.array(z.string()).nullish() }).nullish(),
      }),
    )
    .optional(),
  favorites: z.array(z.object({ provider: z.string(), model: z.string() })).optional(),
  defaultModelSelection: z.object({ instanceId: z.string(), model: z.string() }).nullish(),
});

const ModelManifest = z.object({
  manifest: z
    .object({ currentModels: z.record(z.string(), z.array(z.string())).optional() })
    .optional(),
});

const DRIVER_NAMES: Record<string, string> = {
  claudeAgent: "Claude",
  codex: "Codex",
  antigravity: "Antigravity",
  cursor: "Cursor",
  grok: "Grok",
  opencode: "OpenCode",
};

const readJson = async <Output>(input: {
  file: string;
  schema: z.ZodType<Output>;
  fallback: Output;
}) => {
  try {
    return input.schema.parse(JSON.parse(await readFile(join(RUNTIME_DIR, input.file), "utf8")));
  } catch {
    return input.fallback;
  }
};

/** "claude-haiku-5-5" reads as "Haiku 5.5"; other models keep their name with spaces. */
const prettyModelName = (model: string) => {
  const spaced = model
    .replace(/^claude-/, "")
    .replace(/(\d)-(\d)/g, "$1.$2")
    .replace(/-/g, " ")
    .trim();
  return model.startsWith("claude-")
    ? spaced.replace(/^./, (letter) => letter.toUpperCase())
    : spaced.replace(/^gpt/i, "GPT");
};

export type ModelChoice = {
  key: string;
  label: string;
  favorite: boolean;
  selection: ModelSelection;
};

export const modelKey = (selection: ModelSelection) => `${selection.instanceId}|${selection.model}`;

export const parseModelKey = (key: string): ModelSelection | undefined => {
  const [instanceId, model] = key.split("|");
  return instanceId && model ? { instanceId, model } : undefined;
};

/** Every model of every enabled provider instance, starred ones first. */
export const loadModelChoices = async (): Promise<{
  choices: ModelChoice[];
  t3Default?: string;
}> => {
  const [settings, manifest] = await Promise.all([
    readJson({ file: "settings.json", schema: Settings, fallback: {} }),
    readJson({ file: "model-manifest.json", schema: ModelManifest, fallback: {} }),
  ]);
  const currentModels = manifest.manifest?.currentModels ?? {};
  const favorites = new Set(
    (settings.favorites ?? []).map((favorite) => `${favorite.provider}|${favorite.model}`),
  );
  const choices = Object.entries(settings.providerInstances ?? {})
    // T3 leaves `enabled` unset for built-in instances it enables by default.
    .filter(([, instance]) => instance.enabled !== false)
    .flatMap(([instanceId, instance]) => {
      const driver = instance.driver ?? instanceId;
      const custom = instance.config?.customModels ?? [];
      const listed = currentModels[instanceId] ?? currentModels[driver] ?? [];
      const providerName = instance.displayName ?? DRIVER_NAMES[driver] ?? driver;
      return [...new Set([...listed, ...custom])].map((model): ModelChoice => {
        const selection = { instanceId, model };
        const key = modelKey(selection);
        return {
          key,
          label: `${providerName} · ${prettyModelName(model)}`,
          favorite: favorites.has(key),
          selection,
        };
      });
    })
    .sort((a, b) => Number(b.favorite) - Number(a.favorite));
  const t3Default = settings.defaultModelSelection
    ? modelKey(settings.defaultModelSelection)
    : undefined;
  return { choices, t3Default };
};
