import { useEffect, useMemo, useRef, useState } from "react";
import { Link, useLocation } from "wouter";
import { MoreHorizontal } from "lucide-react";
import { toast } from "sonner";

import { Button } from "@/components/ui/button";
import { Checkbox } from "@/components/ui/checkbox";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "@/components/ui/table";
import { attempt, ConfirmDialog, draggingFiles, runCard } from "@/cards/commands";
import { changeImage, download, exportCard, size, useCard, useCardImage, useLibrary, type Card } from "@/cards/store";
import {
  cardName,
  deleteFiles,
  listFiles,
  readFile,
  readVolumes,
  writeFiles,
  type CardFile,
  type TextMode,
  type Volume,
} from "@/tecos/card";
import { cn } from "@/lib/utils";
import * as emulator from "@/emulator/emulator.mjs";
import { useEmulator } from "@/emulator/useEmulator";
import { useTitle } from "@/shell/Shell";
import { routes } from "@/shell/routes";
import { when } from "./CardTable";
import { NotFound } from "./NotFound";
import { RenameDialog } from "./RenameDialog";

// One card: its volumes down the left and the chosen volume's files on the
// right, to download, upload, drop in and delete. Each change is saved as the
// card's next version.
export function CardPage({ id }: { id: string }) {
  const { status } = useLibrary();
  const card = useCard(id);
  useTitle(card?.name ?? (status === "loading" ? "Cards" : "No such card"));
  if (!card) {
    if (status === "loading") return <p className="text-muted-foreground p-6 text-sm">Reading the library…</p>;
    return <NotFound what={`No card called “${id}”.`} />;
  }
  return <CardView card={card} />;
}

function CardView({ card }: { card: Card }) {
  const [renaming, setRenaming] = useState(false);
  const [, navigate] = useLocation();
  // The card in the emulator is the machine's until it is powered off (WB-5).
  const running = useLibrary().running === card.id;
  const machine = useEmulator();
  // The running card's drives are the machine's: CD may have moved them.
  const live = running && machine.card?.id === card.id ? machine : null;
  const { image, problem } = useCardImage(card);
  const read = useMemo(() => {
    if (!image) return null;
    try {
      return { volumes: readVolumes(image), problem: null };
    } catch (e) {
      return { volumes: [], problem: e instanceof Error ? e.message : String(e) };
    }
  }, [image]);
  const [chosen, setChosen] = useState<number | null>(null);
  const volumes = read?.volumes ?? [];
  const volume = volumes.find((v) => v.index === chosen) ?? volumes.find((v) => v.drive === "A") ?? volumes[0];

  return (
    <div className="flex min-h-full flex-col">
      <div className="flex flex-wrap items-center justify-between gap-2 border-b px-4 py-4 md:px-6">
        <div className="min-w-0">
          <p className="text-muted-foreground text-xs">
            <Link href={routes.cards} className="hover:underline">
              Cards
            </Link>{" "}
            / {card.name}
          </p>
          <h1 className="truncate text-xl font-semibold">{card.name}</h1>
          <p className="text-muted-foreground text-sm">
            {size(card.size)} · {volumes.length} volumes · changed {when(card.lastUsed)}
          </p>
        </div>
        <div className="flex flex-wrap gap-2">
          <Button variant="outline" onClick={() => setRenaming(true)}>
            Rename…
          </Button>
          <Button variant="outline" onClick={() => attempt("Export", () => exportCard(card.id))}>
            Export image
          </Button>
          <Button onClick={() => runCard(card, navigate)}>{running ? "Go to the emulator" : "Run in emulator"}</Button>
        </div>
      </div>

      {running && (
        <p className="border-b bg-amber-50 px-6 py-2 text-sm text-amber-900 dark:bg-amber-950 dark:text-amber-200" data-testid="in-emulator">
          {live?.customRom ? "A local ROM is running. Restore the supplied ROM or power off before changing files here." : <>
          In the emulator. Files added or deleted here go on the card while Tecos waits at its prompt, and the machine
          then resets: work a program hasn't saved is lost, as on the board. What Tecos writes shows here once saved.</>}
        </p>
      )}
      {(problem || read?.problem) && (
        <p role="alert" className="text-destructive px-6 py-4 text-sm">
          This card can't be read: {problem ?? read?.problem}
        </p>
      )}
      {!image && !problem && <p className="text-muted-foreground px-6 py-4 text-sm">Reading the card…</p>}

      {image && volume && (
        <div className="flex min-h-0 flex-1 flex-col md:flex-row">
          <Volumes
            volumes={live ? volumes.map((v) => ({ ...v, drive: live.drives.find((d) => d.index === v.index)?.drive ?? null })) : volumes}
            current={volume}
            onChoose={setChosen}
            live={Boolean(live?.liveDrives)}
          />
          <Files card={card} image={image} volume={volume} running={running} editable={Boolean(live?.editable)} />
        </div>
      )}
      <RenameDialog card={renaming ? card : null} onClose={() => setRenaming(false)} />
    </div>
  );
}

function Volumes({
  volumes,
  current,
  onChoose,
  live,
}: {
  volumes: Volume[];
  current: Volume;
  onChoose: (index: number) => void;
  live: boolean;
}) {
  return (
    <section aria-label="Volumes" className="shrink-0 border-b p-3 md:w-60 md:border-r md:border-b-0">
      <h2 className="text-muted-foreground mb-2 px-1 text-xs font-medium tracking-wide uppercase">Volumes</h2>
      <ul className="flex gap-1 overflow-x-auto md:flex-col">
        {volumes.map((v) => (
          <li key={v.index}>
            <button
              type="button"
              aria-current={v.index === current.index ? "true" : undefined}
              onClick={() => onChoose(v.index)}
              className={cn(
                "w-full min-w-36 rounded-md px-2 py-1.5 text-left text-sm",
                v.index === current.index ? "bg-accent text-accent-foreground" : "hover:bg-accent/50",
              )}
            >
              <span className="flex justify-between gap-2">
                <span className="font-medium">
                  {v.drive ? `${v.drive}: ` : ""}
                  {v.label}
                </span>
                <span className="text-muted-foreground">{size(v.bytes)}</span>
              </span>
              <span className="text-muted-foreground block text-xs">
                {v.fileCount ? `${v.fileCount} files${v.free === null ? "" : ` · ${size(v.free)} free`}` : "Empty"}
                {v.readOnly && " · read-only"}
              </span>
              {v.problem && <span className="text-destructive block text-xs">Damaged: {v.problem}</span>}
            </button>
          </li>
        ))}
      </ul>
      <p className="text-muted-foreground mt-2 hidden px-1 text-xs md:block">
        {live ? "A letter shows the drive a volume is on in the running machine." : "A letter shows the drive a volume is on at power-on."}
      </p>
    </section>
  );
}

const keyOf = (f: { name: string; user: number }) => `${f.user}:${f.name}`;

function Files({
  card,
  image,
  volume,
  running,
  editable,
}: {
  card: Card;
  image: Uint8Array;
  volume: Volume;
  running: boolean;
  editable: boolean;
}) {
  // A read-only volume takes no changes, and the card in the emulator takes
  // them only while Tecos waits at its prompt (WB-6).
  const locked = running && !editable;
  const fixed = volume.readOnly || locked;
  /** Change the card: through the emulator, which saves and resets, if it is running there. */
  const apply = async (change: (image: Uint8Array) => Uint8Array) => {
    if (running) await emulator.editCard(change);
    else await changeImage(card.id, change);
    return true;
  };
  const files = useMemo(() => listFiles(image, volume.index), [image, volume.index]);
  const [selected, setSelected] = useState<Set<string>>(new Set());
  const [deleting, setDeleting] = useState<CardFile[]>([]);
  const [dropping, setDropping] = useState(false);
  const [mode, setMode] = useState<TextMode>("auto");
  const chooser = useRef<HTMLInputElement>(null);
  useEffect(() => setSelected(new Set()), [volume.index, card.id]);

  // User areas are shown only where a file is outside area 0 (WB-13).
  const users = files.some((f) => f.user !== 0);
  const chosen = files.filter((f) => selected.has(keyOf(f)));
  const toggle = (f: CardFile, on: boolean) =>
    setSelected((now) => {
      const next = new Set(now);
      if (on) next.add(keyOf(f));
      else next.delete(keyOf(f));
      return next;
    });

  // A file Tecos can't read, such as one whose entry names a block past the
  // volume's end, isn't downloaded; the toast says why, in Tecos's words.
  const save = (f: CardFile) =>
    void attempt(`Download of ${f.name}`, async () => {
      const bytes = readFile(image, volume.index, f, mode);
      download(new Blob([bytes as Uint8Array<ArrayBuffer>], { type: "application/octet-stream" }), f.name);
    });

  function upload(list: File[]) {
    return attempt("Upload", () => uploadFiles(list));
  }

  async function uploadFiles(list: File[]) {
    if (fixed) {
      toast.error(locked ? `${card.name} is busy in the emulator` : `${volume.label} is read-only`, {
        description: locked ? "Power off or wait for the supplied ROM’s prompt." : "Files can't be added to it.",
      });
      return;
    }
    const named: { name: string; bytes: Uint8Array }[] = [];
    const bad: string[] = [];
    for (const file of list) {
      const name = cardName(file.name);
      if (name) named.push({ name, bytes: new Uint8Array(await file.arrayBuffer()) });
      else bad.push(file.name);
    }
    if (bad.length)
      toast.error(`${bad.join(", ")} can't go on the card`, {
        description: "A CP/M name is up to 8 letters or digits, then a dot and up to 3 more, as in GAME.COM.",
      });
    if (!named.length) return;
    await apply((img) => writeFiles(img, volume.index, named, mode));
    toast.success(named.length === 1 ? `${named[0].name} added to ${volume.label}` : `${named.length} files added to ${volume.label}`);
  }

  async function remove(list: CardFile[]) {
    const done = await attempt("Delete", () => apply((img) => deleteFiles(img, volume.index, list)));
    if (!done) return;
    setSelected(new Set());
    toast.success(list.length === 1 ? `${list[0].name} deleted` : `${list.length} files deleted`);
  }

  return (
    <section
      aria-label="Files"
      className="relative flex min-w-0 flex-1 flex-col gap-3 p-3 md:p-4"
      onDragOver={(e) => {
        if (!draggingFiles(e) || fixed) return;
        e.preventDefault();
        setDropping(true);
      }}
      onDragLeave={(e) => e.currentTarget === e.target && setDropping(false)}
      onDrop={(e) => {
        if (!draggingFiles(e)) return;
        e.preventDefault();
        setDropping(false);
        void upload([...(e.dataTransfer?.files ?? [])]);
      }}
    >
      <div className="flex flex-wrap items-center gap-2">
        <h2 className="mr-auto font-medium">
          {volume.label} <span className="text-muted-foreground text-sm font-normal">{files.length} files</span>
        </h2>
        {chosen.length > 0 && (
          <>
            <span className="text-muted-foreground text-sm" data-testid="file-selection">
              {chosen.length} selected
            </span>
            <Button size="sm" variant="outline" onClick={() => chosen.forEach(save)}>
              Download
            </Button>
            <Button size="sm" variant="outline" disabled={fixed} onClick={() => setDeleting(chosen)}>
              Delete…
            </Button>
          </>
        )}
        <label className="text-muted-foreground flex items-center gap-1 text-sm">
          Text
          <select
            aria-label="Copy as"
            className="border-input bg-background h-8 rounded-md border px-2 text-sm"
            value={mode}
            onChange={(e) => setMode(e.currentTarget.value as TextMode)}
            title="How files are copied on and off the card. By file: a file whose bytes are all text goes on as CP/M text, with CRLF line ends and a ^Z at its end, and comes off with LF line ends and no ^Z; .COM, .SVC, .RTL, .BIN and any file with other bytes are copied as they are."
          >
            <option value="auto">text or binary, by file</option>
            <option value="text">text</option>
            <option value="raw">binary, as it is</option>
          </select>
        </label>
        <Button size="sm" disabled={fixed} onClick={() => chooser.current?.click()}>
          Upload…
        </Button>
        <input
          ref={chooser}
          type="file"
          multiple
          hidden
          data-testid="upload-chooser"
          onChange={(e) => {
            const list = [...(e.currentTarget.files ?? [])];
            e.currentTarget.value = "";
            if (list.length) void upload(list);
          }}
        />
      </div>

      {files.length === 0 ? (
        <p className="text-muted-foreground text-sm">No files on {volume.label}.</p>
      ) : (
        <div className="overflow-x-auto rounded-md border">
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead className="w-8">
                  <Checkbox
                    aria-label="Select all files"
                    checked={chosen.length === files.length || (chosen.length > 0 && "indeterminate")}
                    onCheckedChange={(on) => setSelected(on ? new Set(files.map(keyOf)) : new Set())}
                  />
                </TableHead>
                <TableHead>Name</TableHead>
                <TableHead className="text-right">Size</TableHead>
                <TableHead>Flags</TableHead>
                {users && <TableHead>User</TableHead>}
                <TableHead className="w-10" />
              </TableRow>
            </TableHeader>
            <TableBody>
              {files.map((f) => (
                <TableRow key={keyOf(f)} data-state={selected.has(keyOf(f)) ? "selected" : undefined}>
                  <TableCell>
                    <Checkbox aria-label={`Select ${f.name}`} checked={selected.has(keyOf(f))} onCheckedChange={(on) => toggle(f, !!on)} />
                  </TableCell>
                  <TableCell className="font-mono">{f.name}</TableCell>
                  <TableCell className="text-right tabular-nums">{size(f.bytes)}</TableCell>
                  <TableCell className="text-muted-foreground text-xs">
                    {[f.readOnly && "R/O", f.system && "SYS"].filter(Boolean).join(" ")}
                  </TableCell>
                  {users && <TableCell className="tabular-nums">{f.user}</TableCell>}
                  <TableCell>
                    <DropdownMenu>
                      <DropdownMenuTrigger asChild>
                        <Button variant="ghost" size="icon-sm" aria-label={`Commands for ${f.name}`}>
                          <MoreHorizontal />
                        </Button>
                      </DropdownMenuTrigger>
                      <DropdownMenuContent align="end">
                        <DropdownMenuItem onSelect={() => save(f)}>Download</DropdownMenuItem>
                        <DropdownMenuSeparator />
                        <DropdownMenuItem variant="destructive" disabled={fixed} onSelect={() => setDeleting([f])}>
                          Delete…
                        </DropdownMenuItem>
                      </DropdownMenuContent>
                    </DropdownMenu>
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </div>
      )}

      {/* Prompt detection can change between frames. Keep the hint and scroll height stable. */}
      {!volume.readOnly && (
        <p className="text-muted-foreground hidden text-center text-xs md:block">
          {running ? "When Upload is enabled, drop" : "Drop"} files here to add them to {volume.label}.
        </p>
      )}
      {dropping && (
        <div className="border-primary bg-background/80 pointer-events-none absolute inset-2 flex items-center justify-center rounded-lg border-2 border-dashed text-sm font-medium">
          Drop to add the files to {volume.label}
        </div>
      )}

      <ConfirmDialog
        open={deleting.length > 0}
        title={deleting.length === 1 ? `Delete ${deleting[0].name}?` : `Delete ${deleting.length} files?`}
        action="Delete"
        onClose={() => setDeleting([])}
        onConfirm={() => void remove(deleting)}
      >
        {deleting.length === 1 ? "The file goes" : "The files go"} from {volume.label} on {card.name}. The card keeps its
        last three versions.
      </ConfirmDialog>
    </section>
  );
}
