name = "moonbitstack/moonecs"

version = "0.1.4"

readme = "README.md"

repository = "https://github.com/moonbitstack/moonecs"

license = "Apache-2.0"

keywords = [
  "ecs",
  "entity-component-system",
  "game",
  "schedule",
  "dag",
  "bevy",
  "moonbit",
]

description = "Data-driven ECS with generational entities, archetype/sparse storage, required components, ComponentHooks, Observers, ChildOf/Children relations, and conflict-free DAG scheduling."

source = "src"

import {
  "moonbitstack/moonast@0.3.3",
  "moonbitstack/moongraph@0.3.6",
  "moonbitstack/moonstl@0.6.1",
  "moonbitstack/moonsync@0.2.1",
}
