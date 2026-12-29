name = "moonbitstack/moonecs"

version = "0.3.0"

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
  "bevy-ecs",
  "hecs",
  "flecs",
]

description = "Data-driven ECS with generational entities, archetype/sparse storage, required components, ComponentHooks, Observers, Pair relations, snapshots, and conflict-free DAG scheduling."

source = "src"

import {
  "moonbitstack/moonast@0.6.0",
  "moonbitstack/moongraph@0.5.0",
  "moonbitstack/moonknob@0.5.0",
  "moonbitstack/moonstl@0.8.0",
  "moonbitstack/moonsync@0.4.0",
  "moonbitstack/moonvar@0.6.0",
}
