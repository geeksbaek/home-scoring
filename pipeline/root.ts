/**
 * 자료(data/, public/, .env)가 있는 폴더와 다른 단계를 부르는 방법.
 * 저장소에서는 이 폴더의 위, 맥미니에서는 실행 파일(bin/home-scoring)이 든 폴더의 위.
 */
import { dirname, join } from "node:path";

/** 묶은 실행 파일(scripts/build-macmini.sh)에서 돌고 있나 */
export const BUNDLED = import.meta.dir.startsWith("/$bunfs");
export const ROOT = BUNDLED ? join(dirname(process.execPath), "..") : join(import.meta.dir, "..");

/** 파이프라인 한 단계를 따로 띄워 끝까지 기다린다. 0이 아닌 코드로 끝나면 던진다. */
export async function step(name: string, ...args: string[]): Promise<void> {
  const cmd =
    name === "verify_identity"
      ? BUNDLED
        ? [join(ROOT, "bin", "verify_identity", "verify_identity")]
        : ["python3", "pipeline/verify_identity.py"]
      : BUNDLED
        ? [process.execPath, name]
        : [process.execPath, `pipeline/${name}.ts`];
  const code = await Bun.spawn([...cmd, ...args], { cwd: ROOT, stdin: "ignore", stdout: "inherit", stderr: "inherit" }).exited;
  if (code !== 0) throw new Error(`${name} 종료 코드 ${code}`);
}
