// Copy the release's Linux x86_64 FFmpeg pin, which the package fetches ahead of the offline build.
const root = Bun.env.NIXFILES_ROOT ?? "";
const version = Bun.env.UPDATE_NEW_VERSION ?? "";
if (root === "" || version === "") throw new Error("NIXFILES_ROOT and UPDATE_NEW_VERSION are required");

const url = `https://raw.githubusercontent.com/Nonary/Vibepollo/${version}/cmake/dependencies/ffmpeg-release.cmake`;
const response = await fetch(url);
if (!response.ok) throw new Error(`${url}: HTTP ${response.status}`);
const cmake = await response.text();

// The Linux x86_64 block overrides the defaults, so its assignments are the last ones in the file.
const lastValue = (name: string): string => {
  const value = [...cmake.matchAll(new RegExp(`set\\(${name} "([^"]+)"\\)`, "g"))].at(-1)?.[1];
  if (value === undefined) throw new Error(`${name} not found in ${url}`);
  return value;
};

const pin = {
  repository: lastValue("FFMPEG_GITHUB_REPO"),
  tag: lastValue("FFMPEG_RELEASE_TAG"),
  sha256: lastValue("FFMPEG_SHA256_Linux_x86_64"),
};
const archive = `https://github.com/${pin.repository}/releases/download/${pin.tag}/Linux-x86_64-ffmpeg.tar.gz`;
const archiveResponse = await fetch(archive, { method: "HEAD" });
if (!archiveResponse.ok) throw new Error(`${archive}: HTTP ${archiveResponse.status}`);
await Bun.write(`${root}/packages/vibepollo/ffmpeg.json`, `${JSON.stringify(pin, null, 2)}\n`);
