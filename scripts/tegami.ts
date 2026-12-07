// Release tooling: `mise run release -- <command>` (version, publish, ...).
// Tegami keeps the version in amber.lua; the git plugin tags it vX.Y.Z, which
// triggers .github/workflows/release.yml. No package.json: bun installs the
// pinned tegami release on first run.
import { readFile, writeFile } from "node:fs/promises";
import { execFileSync } from "node:child_process";
import { join } from "node:path";
import { tegami, WorkspacePackage, type TegamiPlugin } from "tegami@1.5.0";
import { runCli } from "tegami@1.5.0/cli";
import { git, GitTagPublishTask } from "tegami@1.5.0/plugins/git";

const VERSION_LINE = /^(local M = \{ version = ")([^"]+)(" \}\s*)$/m;

class AmberPackage extends WorkspacePackage {
  readonly name = "amber";
  readonly manager = "lua";
  private current: string;

  constructor(
    readonly path: string,
    private source: string,
  ) {
    super();
    const match = VERSION_LINE.exec(source);
    if (!match) throw new Error("amber.lua: version line not found");
    this.current = match[2];
  }

  get version() {
    return this.current;
  }

  setVersion(version: string) {
    this.source = this.source.replace(VERSION_LINE, `$1${version}$3`);
    this.current = version;
  }

  async write() {
    await writeFile(join(this.path, "amber.lua"), this.source);
  }
}

class AmberPublishTask extends GitTagPublishTask<AmberPackage> {
  async status() {
    const tag = `v${this.pkg.version}`;
    const out = execFileSync("git", ["ls-remote", "--tags", "origin", `refs/tags/${tag}`], {
      cwd: this.pkg.path,
      encoding: "utf8",
    });
    if (!out.trim()) return "pending" as const;
  }
}

const amber: TegamiPlugin = {
  name: "amber",
  enforce: "pre",
  async resolve() {
    const source = await readFile(join(this.cwd, "amber.lua"), "utf8");
    this.graph.add(new AmberPackage(this.cwd, source));
  },
  initPublishPlan({ plan }) {
    for (const [id, packagePlan] of plan.packages) {
      const pkg = this.graph.get(id);
      if (pkg instanceof AmberPackage) packagePlan.git = { tag: `v${pkg.version}` };
    }
  },
  publishPreflight({ pkg }) {
    if (pkg instanceof AmberPackage) return { shouldPublish: true };
  },
  publishTasks({ plan }) {
    return plan
      .getPackagesToPublish()
      .map((pkg) => pkg instanceof AmberPackage && new AmberPublishTask(pkg));
  },
  async applyDraft(draft) {
    for (const pkg of this.graph.getPackages()) {
      if (!(pkg instanceof AmberPackage)) continue;
      const bumped = draft.getPackageDraft(pkg.id)?.bumpVersion(pkg);
      if (!bumped) continue;
      pkg.setVersion(bumped);
      await pkg.write();
    }
  },
};

await runCli(tegami({ cwd: process.cwd(), plugins: [amber, git()] }));
