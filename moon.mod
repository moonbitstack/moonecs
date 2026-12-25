name = "moonbitstack/moonecs"

version = "0.2.1"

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

description = "Data-driven ECS with generational entities, archetype/sparse storage, required components, ComponentHooks, Observers, ChildOf/Children relations, and conflict-free DAG scheduling."

source = "src"

import {
  "moonbitstack/moonast@0.4.0",
  "moonbitstack/moongraph@0.4.1",
  "moonbitstack/moonstl@0.7.1",
  "moonbitstack/moonsync@0.3.1",
}
