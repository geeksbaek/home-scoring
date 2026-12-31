/**
 * 맥미니용 실행 파일(bin/home-scoring)의 입구: home-scoring <단계> [옵션…]
 * 단계마다 저장소의 스크립트 하나이고, 부른 것만 실행된다.
 */
import { ROOT } from "./root";

const STEPS: Record<string, () => Promise<unknown>> = {
  daily: () => import("./daily"),
  collect: () => import("./collect"),
  identity: () => import("./identity"),
  collect_coords: () => import("./collect_coords"),
  collect_slope: () => import("./collect_slope"),
  collect_schools: () => import("./collect_schools"),
  collect_kb_price: () => import("./collect_kb_price"),
  commute: () => import("./commute"),
  sync: async () => (await import("./sync")).sync(),
  molit_press: async () => (await import("../scripts/collect_molit_press")).main(),
};

const [name] = process.argv.splice(2, 1);
const start = STEPS[name ?? ""];
if (!start) {
  console.error(`사용법: home-scoring <${Object.keys(STEPS).join("|")}> [옵션…]`);
  process.exit(2);
}
// 상대 경로(data/…, public/…)를 쓰는 단계가 있다
process.chdir(ROOT);
await start();
