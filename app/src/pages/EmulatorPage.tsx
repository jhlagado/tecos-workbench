import { Button } from "@/components/ui/button";
import { useTitle } from "@/shell/Shell";
import { viewerAddress } from "@/shell/routes";

// The TEC-1G running Tecos. The emulator moves here from the Viewer during
// Milestone 1; until then this page sends the user to the Viewer.
export function EmulatorPage() {
  useTitle("Emulator");
  return (
    <div className="flex flex-col items-start gap-4 p-6">
      <h1 className="text-xl font-semibold">Emulator</h1>
      <p className="text-muted-foreground max-w-prose text-sm">
        The TEC-1G running Tecos moves to this page. Until it does, it runs in the Viewer at its own address.
      </p>
      <Button asChild>
        <a href={viewerAddress} target="_blank" rel="noopener">
          Open the Viewer
        </a>
      </Button>
    </div>
  );
}
