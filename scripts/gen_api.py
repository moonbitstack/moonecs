"""Regenerate docs/api.html from every package's pkg.generated.mbti and the
`///` doc comments in its sources. Run from the repository root with
`python3 scripts/gen_api.py`. The page is deterministic; CI reruns it and
requires an empty diff."""

import html
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

PACKAGES = [
    {
        "key": "moonecs",
        "folder": "src",
        "module": "moonbitstack/moonecs",
        "en": "Root facade: constructors for a world and a schedule, plus the access-set helper.",
        "zh": "根门面：构造 World 与 Schedule 的快捷函数，以及访问集助手。",
    },
    {
        "key": "spec",
        "folder": "src/spec",
        "module": "moonbitstack/moonecs/spec",
        "en": "Pure contracts shared by every runtime package: entity handles, component metadata, lifecycle events, trigger payloads, access sets and the open Plugin trait.",
        "zh": "所有运行时包共享的纯契约：实体句柄、组件元数据、生命周期事件、观察者载荷、访问集与开放 trait Plugin。",
    },
    {
        "key": "world",
        "folder": "src/world",
        "module": "moonbitstack/moonecs/world",
        "en": "Entity storage: generational slots, archetype masks, columnar component data, relations, hooks, observers and deferred commands.",
        "zh": "实体存储：世代槽位、archetype 位掩码、列式组件数据、关系、钩子、观察者与延迟命令。",
    },
    {
        "key": "sched",
        "folder": "src/sched",
        "module": "moonbitstack/moonecs/sched",
        "en": "Conflict-checked scheduling: systems declare their access sets, the schedule builds a DAG and dispatches topological waves.",
        "zh": "冲突检查调度：系统声明访问集，调度器构建有向无环图并按拓扑波次派发。",
    },
    {
        "key": "laws",
        "folder": "src/laws",
        "module": "moonbitstack/moonecs/laws",
        "en": "Pure propositions proved with moon prove: generation monotonicity, wave bounds, relation and slot invariants.",
        "zh": "由 moon prove 检验的纯命题：世代单调、波次上界、关系与槽位不变量。",
    },
]

CURATED = {
    "world": "Creates an empty World; shortcut for World::new.",
    "schedule": "Creates an empty Schedule; shortcut for Schedule::new.",
    "access": "Builds an AccessSet from optional reads and writes arrays.",
    "Entity": "Generational entity handle: a slot index paired with the generation issued for that slot. A stale generation is never alive.",
    "ComponentId": "Opaque dense component identifier assigned at registration. Its id is the bit position in entity masks and the key of the data columns.",
    "ComponentMeta": "Registration descriptor for one component: identity, display name, storage kind, required component ids and default value.",
    "StorageKind": "Storage strategy selected per component at registration.",
    "StorageKind.Table": "Dense archetype table storage; entities sharing a mask share one table row layout.",
    "StorageKind.Sparse": "Sparse-set storage for components scattered across entities.",
    "HookEvent": "Lifecycle event delivered to hooks and observers.",
    "HookEvent.OnAdd": "Component inserted for the first time on the entity.",
    "HookEvent.OnInsert": "Fired after every insert write, on the new component or a replaced one.",
    "HookEvent.OnReplace": "Existing component overwritten instead of newly added.",
    "HookEvent.OnRemove": "Component removed from the entity before its bit is cleared.",
    "Trigger": "Observer payload identifying the entity, component and lifecycle event.",
    "AccessSet": "Declared read and write sets for one system; the scheduler compares access sets without inspecting system behaviour.",
    "AccessSet::new": "Creates an access set from optional reads and writes arrays.",
    "AccessSet::conflicts_with": "Returns true when either set writes a component the other reads or writes.",
    "Plugin": "Open trait for subsystems outside the core: implement it for your own type to contribute systems without modifying moonecs.",
    "Command": "Deferred structural edit queued on a world and applied by flush().",
    "Command.SetComponent": "Write a component value during flush, expanding requirements like insert.",
    "Command.Despawn": "Despawn an entity during flush.",
    "World": "Runtime entity storage holding generational slots, component metadata, masks, columnar data, relations, hooks, observers and the deferred command queue. Pure data, no graphics and no I/O.",
    "World::new": "Creates an empty world with tick 1.",
    "World::register_component": "Registers a component display name with optional storage kind, required component ids and default value; returns its ComponentId.",
    "World::spawn": "Allocates an entity, reusing a free slot with its stored generation when available, otherwise appending a new slot.",
    "World::is_alive": "True while the handle's slot is live and its generation matches the slot generation.",
    "World::insert": "Writes a component value. Missing required components are inserted recursively first; then hooks fire and finally observers receive the insert trigger.",
    "World::has": "True when the live entity currently has the component bit set.",
    "World::get": "Returns the stored component value when the component is present on a live entity.",
    "World::get_at": "Bracket read alias: world[(entity, component)].",
    "World::set_at": "Bracket write alias: world[(entity, component)] = value forwards to insert.",
    "World::remove": "Removes a component: observers fire before the OnRemove hook, then the value and mask bit are cleared.",
    "World::changed_since": "True when the component was written at or after since_tick.",
    "World::despawn": "Frees an entity: detaches parent and children links, removes every component, bumps the slot generation and returns the slot to the free list.",
    "World::set_parent": "Attaches child to parent in both directions; self-parenting and dead handles are ignored.",
    "World::parent_of": "Returns the attached parent handle when the child is alive.",
    "World::children_of": "Returns the current children of a live parent, or an empty array.",
    "World::on_hook": "Registers a callback for lifecycle events of one component.",
    "World::observe": "Registers a named observer that receives a Trigger for lifecycle events.",
    "World::query1": "Returns every live entity holding the given component.",
    "World::queue": "Queues a structural Command for the next flush.",
    "World::flush": "Applies queued commands in FIFO order: SetComponent writes and Despawn calls.",
    "World::advance_tick": "Advances the world tick and returns the new value.",
    "Schedule": "Execution plan: stores registered systems, derives conflict-free topological waves through moongraph and dispatches them sequentially or in parallel.",
    "Schedule::new": "Creates an empty schedule.",
    "Schedule::add_system": "Registers a system by name with its access set, run function and optional explicit after names.",
    "Schedule::build_waves": "Builds the conflict graph and returns its topological generations; raises @moongraph.Refused on a cycle.",
    "Schedule::run": "Builds waves and executes each system sequentially, returning the executed waves.",
    "Schedule::run_parallel": "Builds waves and dispatches waves with more than one system through @par.par_for; single-system waves run inline.",
    "SystemEntry": "One registered system: display name, declared access set, explicit after constraints and run function.",
    "law_archetype_count_nonneg": "Archetype and sparse component counts remain non-negative.",
    "law_entity_gen_monotone": "Despawning and reallocating an entity slot strictly increments its generation.",
    "law_schedule_wave_bound": "A schedule with at least one system yields between one and n waves.",
    "law_relation_parent_not_self": "Entity hierarchy ChildOf relation forbids self-parenting.",
    "law_slot_index_valid": "An entity slot index stays inside [0, capacity - 1].",
}

FIELD_NOTES = {
    "Entity.index": "Slot index in the world.",
    "Entity.generation": "Generation counter issued with the handle.",
    "ComponentId.id": "Dense integer id.",
    "ComponentMeta.id": "Component identity.",
    "ComponentMeta.name": "Display name used for diagnostics.",
    "ComponentMeta.storage": "Storage kind for this component.",
    "ComponentMeta.required": "Component ids inserted before this one.",
    "ComponentMeta.default_val": "Value used when a requirement auto-fills this component.",
    "Trigger.entity": "Entity that changed.",
    "Trigger.event": "Lifecycle event kind.",
    "Trigger.component": "Component involved in the event.",
    "AccessSet.reads": "Component ids the system reads.",
    "AccessSet.writes": "Component ids the system writes.",
}

DECL = re.compile(r"^pub(?:\((?:all|open)\))?\s+(fn|let|struct|enum|suberror|trait|typealias|type)\s+([A-Za-z_]\w*(?:::[A-Za-z_]\w*)?)")


def sources(folder):
    for path in sorted((ROOT / folder).glob("*.mbt")):
        if path.name.endswith(("_test.mbt", "_wbtest.mbt")):
            continue
        yield path.read_text(encoding="utf-8").splitlines()


def docs_of(folder):
    """Map declared names to their `///` documentation text."""
    out = {}
    for lines in sources(folder):
        pending = []
        for line in lines:
            stripped = line.strip()
            if stripped == "///|":
                pending = []
                continue
            if stripped.startswith("///"):
                pending.append(stripped[3:].strip())
                continue
            if stripped.startswith("#"):
                continue
            m = DECL.match(line)
            if m:
                if pending:
                    out[m.group(2)] = " ".join(pending)
                pending = []
                continue
            pending = []
    return out

def items_of(folder):
    lines = (ROOT / folder / "pkg.generated.mbti").read_text(encoding="utf-8").splitlines()
    items, block, derives = [], None, []
    for line in lines:
        m = re.match(r"#derive\((.*)\)$", line)
        if m:
            derives = [part.strip().split(".")[-1] for part in m.group(1).split(",")]
            continue
        if block is not None:
            if line.startswith("}"):
                items.append(block)
                block = None
            else:
                block["body"].append(line.strip())
            continue
        if not line.startswith("pub"):
            continue
        m = re.match(r"pub(?:\((?:all|open)\))?\s+(enum|struct|suberror|trait)\s+(\w+)", line)
        if m:
            block = {
                "kind": m.group(1),
                "name": m.group(2),
                "sig": line.rstrip(" {"),
                "public_fields": "(all)" in line or "pub(all)" in line,
                "body": [],
                "derives": derives,
            }
            derives = []
            if not line.rstrip().endswith("{"):
                items.append(block)
                block = None
            continue
        m = re.match(r"pub fn (\w+)::(\w+)", line)
        if m:
            items.append({"kind": "method", "name": m.group(1) + "::" + m.group(2), "sig": line, "owner": m.group(1)})
            continue
        m = re.match(r"pub fn (\w+)", line)
        if m:
            items.append({"kind": "fn", "name": m.group(1), "sig": line})
            continue
        m = re.match(r"pub let (\w+)", line)
        if m:
            items.append({"kind": "let", "name": m.group(1), "sig": line})
            continue
        m = re.match(r"pub (typealias|type) (\w+)", line)
        if m:
            items.append({"kind": m.group(1), "name": m.group(2), "sig": line})
            continue
    return items


def prose(text):
    text = html.escape(text)
    return re.sub(r"`([^`]+)`", r"<code>\1</code>", text)


def anchor(pkg, name):
    return pkg + "-" + name.replace("::", "-").lower()


def doc_for(pkg, name, docs):
    return CURATED.get(name) or docs.get(name) or ""


def render():
    toc, body = [], []
    for pkg in PACKAGES:
        key, folder = pkg["key"], pkg["folder"]
        items = items_of(folder)
        docs = docs_of(folder)
        fns = sorted([i for i in items if i["kind"] in ("fn", "let")], key=lambda i: i["name"].lower())
        type_order = {"struct": 0, "enum": 1, "suberror": 2, "trait": 3, "type": 4, "typealias": 5}
        types = sorted([i for i in items if i["kind"] in type_order], key=lambda i: (type_order[i["kind"]], i["name"].lower()))
        methods = {}
        for i in items:
            if i["kind"] == "method":
                methods.setdefault(i["owner"], []).append(i)

        all_names = {i["name"] for i in items}
        toc.append(f'<a href="#pkg-{key}"><b>{key}</b><span>{len(all_names)} items</span></a>')
        for t in types:
            toc.append(f'<a class="sub" href="#{anchor(key, t["name"])}">{t["name"]}</a>')
        for f in fns:
            toc.append(f'<a class="sub" href="#{anchor(key, f["name"])}">{f["name"]}</a>')

        body.append(f'<section class="api-pkg" id="pkg-{key}">')
        body.append(f'<div class="api-pkg-head"><span class="k">{key}</span><h2>{key}</h2><code>{pkg["module"]}</code></div>')
        body.append(f'<p data-zh="{html.escape(pkg["zh"], quote=True)}">{html.escape(pkg["en"])}</p>')

        shown = set()

        for f in fns:
            d = doc_for(key, f["name"], docs) or docs.get(f["name"], "")
            body.append(f'<div class="api-entry" id="{anchor(key, f["name"])}">')
            body.append(f'<h3><span class="kind {f["kind"]}">{f["kind"]}</span><span class="nm">{f["name"]}</span></h3>')
            body.append(f'<pre class="api-sig">{html.escape(f["sig"])}</pre>')
            if d:
                body.append(f'<div class="api-doc"><p>{prose(d)}</p></div>')
            body.append("</div>")
            shown.add(f["name"])

        for t in types:
            name = t["name"]
            body.append(f'<div class="api-entry" id="{anchor(key, name)}">')
            body.append(f'<h3><span class="kind {t["kind"]}">{t["kind"]}</span><span class="nm">{name}</span></h3>')
            d = doc_for(key, name, docs)
            if d:
                body.append(f'<div class="api-doc"><p>{prose(d)}</p></div>')
            sig = t["sig"] + (" {" if t["body"] else "")
            body.append(f'<pre class="api-sig">{html.escape(sig)}</pre>')
            if t["kind"] == "enum" and t["body"]:
                lis = []
                for raw in t["body"]:
                    v = re.match(r"([A-Z]\w*)", raw)
                    note = doc_for(key, name + "." + v.group(1), docs) if v else ""
                    lis.append(f'<li><span>{html.escape(raw)}</span>' + (f"<small>{prose(note)}</small>" if note else "") + "</li>")
                body.append(f'<ul class="api-variants">{"".join(lis)}</ul>')
            elif t["kind"] == "trait" and t["body"]:
                lis = "".join(f"<li>{html.escape(line)}</li>" for line in t["body"])
                body.append(f'<ul class="api-variants">{lis}</ul>')
            elif t["kind"] == "struct" and t["public_fields"] and t["body"]:
                lis = []
                for line in t["body"]:
                    field = re.match(r"([a-z_]\w*)\s*:", line)
                    note = FIELD_NOTES.get(name + "." + field.group(1), "") if field else ""
                    lis.append(f'<li><span>{html.escape(line)}</span>' + (f"<small>{prose(note)}</small>" if note else "") + "</li>")
                body.append(f'<ul class="api-variants">{"".join(lis)}</ul>')
            meta = []
            if t["derives"]:
                meta.append("derives " + ", ".join(f"<code>{html.escape(n)}</code>" for n in t["derives"]))
            if meta:
                body.append(f'<div class="api-meta">{" · ".join(meta)}</div>')
            ms = sorted(methods.get(name, []), key=lambda i: i["name"].lower())
            if ms:
                body.append('<div class="api-members">')
                for m in ms:
                    md = doc_for(key, m["name"], docs)
                    body.append(f'<div class="api-entry" id="{anchor(key, m["name"])}">')
                    body.append(f'<h3><span class="kind method">method</span><span class="nm">{m["name"]}</span></h3>')
                    body.append(f'<pre class="api-sig">{html.escape(m["sig"])}</pre>')
                    if md:
                        body.append(f'<div class="api-doc"><p>{prose(md)}</p></div>')
                    body.append("</div>")
                    shown.add(m["name"])
                body.append("</div>")
            shown.add(name)
            body.append("</div>")

        missing = sorted(all_names - shown)
        if missing:
            raise SystemExit(f"{key}: the reference leaves out {', '.join(missing)}")
        body.append("</section>")

    body.append(
        '<div class="pager"><a class="btn btn-ghost" href="guide.html">← Guide</a>'
        '<a class="btn btn-ghost" href="index.html">Home</a>'
        '<a class="btn btn-ghost" href="https://github.com/moonbitstack/moonecs" rel="noopener">GitHub</a></div>'
    )
    page = (ROOT / "docs" / "api.template.html").read_text(encoding="utf-8")
    page = page.replace("<!-- toc -->", "\n        ".join(toc)).replace("<!-- body -->", "\n        ".join(body))
    (ROOT / "docs" / "api.html").write_text(page, encoding="utf-8", newline="\n")
    print("api.html written:", sum(1 for _ in toc), "contents entries")


if __name__ == "__main__":
    render()
