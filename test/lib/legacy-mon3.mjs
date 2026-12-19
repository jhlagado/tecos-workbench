// The legacy monitor is a guest fixture for historical keyboard and LCD
// tests. Viewer starter cards ship the standalone compatibility service.
// The fixture is marked read-only, as a developer marks a build of their
// own, so the page's power-on leaves it in place of the starter card's.
import { mon3Svc } from "../../tec-os/test/lib/mon3.mjs";
import { volume } from "../../tec-os/test/lib/fixtures.mjs";

let built;

export async function legacyMon3(image) {
  built ??= mon3Svc();
  volume(image, "A").write("MON3.SVC", (await built).file, { readOnly: true });
  return image;
}
