///|
/// Parsed metadata extracted from one `#ecs.component(...)` declaration.
#derive(Eq, @debug.Debug)
pub(all) struct ComponentSpec {
  type_name : String
  name : String
  storage : @spec.StorageKind
  required : Array[String]
  default_val : String
}

///|
/// Parsed metadata extracted from one `#ecs.system(...)` function declaration.
#derive(Eq, @debug.Debug)
pub(all) struct SystemSpec {
  func_name : String
  name : String
  reads : Array[String]
  writes : Array[String]
  res_reads : Array[String]
  res_writes : Array[String]
  after : Array[String]
  set_name : String?
}

///|
/// Parsed metadata extracted from one `#ecs.event(...)` declaration.
#derive(Eq, @debug.Debug)
pub(all) struct EventSpec {
  type_name : String
  name : String
}

///|
/// Complete ECS declaration set scanned from a MoonBit source file.
#derive(Eq, @debug.Debug)
pub(all) struct EcsModule {
  components : Array[ComponentSpec]
  systems : Array[SystemSpec]
  events : Array[EventSpec]
}

///|
fn parse_storage(raw : String?) -> Result[@spec.StorageKind, String] {
  match raw {
    None | Some("Table") => Ok(@spec.StorageKind::Table)
    Some("Sparse") => Ok(@spec.StorageKind::Sparse)
    Some(other) =>
      Err("invalid #ecs.component storage '\{other}': expected Table or Sparse")
  }
}

///|
fn push_unique(dst : Array[String], val : String) -> Unit {
  if !dst.contains(val) {
    dst.push(val)
  }
}

///|
fn extract_param_access(
  params : Array[@gen.Param],
  reads : Array[String],
  writes : Array[String],
  res_reads : Array[String],
  res_writes : Array[String],
) -> Unit {
  for p in params {
    let ty = match p.ty {
      Some(t) => t
      None => continue
    }
    match @gen.type_args(ty) {
      Some((head, args)) =>
        for arg in args {
          match head {
            "Read" | "Query" => push_unique(reads, arg)
            "Write" | "QueryMut" => push_unique(writes, arg)
            "Res" => push_unique(res_reads, arg)
            "ResMut" => push_unique(res_writes, arg)
            _ => ()
          }
        }
      None => ()
    }
  }
}

///|
/// Scan a MoonBit source string via `moonast` and extract all
/// `#ecs.component`, `#ecs.system`, and `#ecs.event` declarations.
pub fn scan(file_name : String, source : String) -> Result[EcsModule, String] {
  let decls = @gen.read(file_name, source) catch {
    e => return Err(Show::to_string(e))
  }
  let comp_spec = @attr.Spec::new("ecs.component")
    .optional("name", @attr.Kind::Str)
    .optional("storage", @attr.Kind::Ident)
    .many("require", @attr.Kind::Ident)
    .optional("default", @attr.Kind::Str)
  let sys_spec = @attr.Spec::new("ecs.system")
    .optional("name", @attr.Kind::Str)
    .many("reads", @attr.Kind::Ident)
    .many("writes", @attr.Kind::Ident)
    .many("res_reads", @attr.Kind::Ident)
    .many("res_writes", @attr.Kind::Ident)
    .many("after", @attr.Kind::Ident)
    .optional("set", @attr.Kind::Str)
  let ev_spec = @attr.Spec::new("ecs.event").optional("name", @attr.Kind::Str)
  let components : Array[ComponentSpec] = []
  let systems : Array[SystemSpec] = []
  let events : Array[EventSpec] = []
  for decl in decls {
    match decl {
      @gen.Decl::Struct(name~, attrs~, ..)
      | @gen.Decl::Enum(name~, attrs~, ..) => {
        for a in @attr.all(attrs, "ecs.component") {
          let args = comp_spec.bind(a, file=file_name) catch {
            e => return Err(Show::to_string(e))
          }
          let storage = match parse_storage(args.str("storage")) {
            Ok(s) => s
            Err(msg) => return Err(msg)
          }
          let required : Array[String] = []
          for req in args.strs("require") {
            push_unique(required, req)
          }
          components.push({
            type_name: name,
            name: args.str("name").unwrap_or(name),
            storage,
            required,
            default_val: args.str("default").unwrap_or(""),
          })
        }
        for a in @attr.all(attrs, "ecs.event") {
          let args = ev_spec.bind(a, file=file_name) catch {
            e => return Err(Show::to_string(e))
          }
          events.push({
            type_name: name,
            name: args.str("name").unwrap_or(name),
          })
        }
      }
      @gen.Decl::Func(name~, params~, attrs~, ..) =>
        for a in @attr.all(attrs, "ecs.system") {
          let args = sys_spec.bind(a, file=file_name) catch {
            e => return Err(Show::to_string(e))
          }
          let reads : Array[String] = []
          let writes : Array[String] = []
          let res_reads : Array[String] = []
          let res_writes : Array[String] = []
          for r in args.strs("reads") {
            push_unique(reads, r)
          }
          for w in args.strs("writes") {
            push_unique(writes, w)
          }
          for r in args.strs("res_reads") {
            push_unique(res_reads, r)
          }
          for w in args.strs("res_writes") {
            push_unique(res_writes, w)
          }
          extract_param_access(params, reads, writes, res_reads, res_writes)
          let after : Array[String] = []
          for dep in args.strs("after") {
            push_unique(after, dep)
          }
          systems.push({
            func_name: name,
            name: args.str("name").unwrap_or(name),
            reads,
            writes,
            res_reads,
            res_writes,
            after,
            set_name: args.str("set"),
          })
        }
      @gen.Decl::Other(..) => ()
    }
  }
  Ok({ components, systems, events, })
}
