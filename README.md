# Build A Tiny Planet — Etapas 1–6

Juego incremental multijugador administrado con Rojo, con persistencia segura, 20 upgrades divididos en cuatro biomas, 16 criaturas coleccionables, Ascension y objetivos diarios/permanentes.

Cada jugador recibe un planeta independiente. El mismo planeta evoluciona visualmente desde un mundo árido hasta un mundo tecnológico, donde aparecen criaturas que el propietario puede descubrir.

## Ejecutar el proyecto

Desde esta carpeta:

```bash
rojo serve default.project.json
```

En Roblox Studio, conecta el plugin Rojo 7.7.0 con `localhost:34872` y acepta la sincronización.

## Progresión

`src/shared/UpgradeConfig.luau` es la fuente central de:

- los cuatro biomas;
- los 20 upgrades;
- costos;
- Energy por segundo;
- Energy por interacción;
- descripciones;
- identificadores visuales;
- hitos de transición.

| Niveles | Bioma de progreso | Transición al completar |
|---:|---|---|
| 1–5 | Barren | Verdant Planet |
| 6–10 | Verdant | Crystal Planet |
| 11–15 | Crystal | Tech Planet |
| 16–20 | Tech | Current Frontier Reached |

Los hitos ocurren al comprar los niveles 5, 10 y 15. El bioma actual se deriva de `UpgradeLevel`; no se guarda como un dato separado.

## Arquitectura

### `src/shared`

- `GameConstants.luau`: constantes del juego y configuración de persistencia.
- `UpgradeConfig.luau`: configuración completa de progresión y biomas.
- `CreatureConfig.luau`: catálogo de 16 criaturas, rarezas, desbloqueos y pesos.
- `AscensionConfig.luau`: recompensa de Ascension, costos y efectos de las cuatro mejoras permanentes.
- `QuestConfig.luau`: catálogo, recompensas, elegibilidad y selección de Daily Missions y Long-Term Goals.

### `src/server`

- `Main.server.luau`: ciclo de vida, remotes, economía, compras, criaturas, feedback y guardado.
- `CreatureService.luau`: spawning, movimiento, validación y descubrimiento autoritativos.
- `CreatureVisuals.luau`: constructores ligeros de criaturas con geometría nativa.
- `DataPersistenceService.luau`: único acceso a `DataStoreService`.
- `PlayerDataService.luau`: fuente de verdad runtime y snapshots derivados.
- `PlanetService.luau`: planeta base, posiciones válidas para criaturas, constructores visuales y restauración acumulativa.
- `RateLimiter.luau`: límites de frecuencia.
- `TEMP_StudioEnergyTest.server.luau`: herramienta temporal Studio-only.

### `src/client`

- `Main.client.luau`: conecta UI y remotes.
- `UIController.luau`: paneles compactos de Energy, bioma y siguiente upgrade.
- `CollectionController.luau`: ventana responsive de colección agrupada por bioma.
- `AscensionController.luau`: confirmación de Ascension y tienda responsive de mejoras cósmicas.
- `QuestController.luau`: ventana responsive con tres misiones diarias y ocho objetivos permanentes.
- `FeedbackController.luau`: feedback breve de Energy, upgrades, biomas y descubrimientos.
- `TEMP_StudioEnergyTest.client.luau`: teclas temporales `T`, `Y` y `R`, sólo en Studio.

## Criaturas y colección

- Hay exactamente cuatro criaturas por bioma: Common, Uncommon, Rare y Legendary.
- La disponibilidad se deriva solamente de `UpgradeLevel`.
- El servidor intenta un spawn cada 20–35 segundos, con un máximo de tres criaturas activas por planeta.
- El servidor selecciona la criatura mediante los pesos 60/28/10/2 y obtiene posiciones del `PlanetService`.
- El propietario descubre una criatura mediante su `ProximityPrompt`; no hay recompensas económicas.
- La colección se abre con el botón `COLLECTION` y muestra el progreso sobre 16.
- Las criaturas activas y los timers no se guardan; únicamente se guardan IDs descubiertos.

## Ascension y Stardust

Al alcanzar exactamente `UpgradeLevel = 20`, el panel de upgrade ofrece `ASCEND`. La ventana de confirmación muestra la recompensa y lo que se reinicia o conserva.

Una Ascension:

- reinicia Energy, UpgradeLevel y el planeta;
- elimina las criaturas activas y reinicia sus timers;
- conserva TotalEnergyEarned, la colección, Stardust, AscensionCount y mejoras permanentes;
- guarda inmediatamente mediante `UpdateAsync` antes de mostrar éxito.

La recompensa centralizada es:

```text
1 + floor(AscensionCount / 2)
```

Después de la primera Ascension aparece `COSMIC UPGRADES`, junto a `COLLECTION`. Contiene exactamente cuatro mejoras, todas con máximo 5 y costos de 1, 2, 3, 4 y 5 Stardust:

| Mejora | Efecto por nivel |
|---|---|
| Cosmic Efficiency | +10% Energy/sec |
| Core Resonance | +10% Energy por interacción |
| Creature Magnetism | -5% intervalo de spawn |
| Rare Signal | +10% al peso de Rare y Legendary |

Los efectos son derivados y autoritativos en servidor; no se guardan estadísticas finales ni se aceptan multiplicadores del cliente.

## Daily Missions y Long-Term Goals

Cada jugador recibe tres Daily Missions distintas. Se seleccionan en servidor desde `QuestConfig.luau`, filtrando por progreso, Ascensions, criaturas restantes y disponibilidad real de Stardust.

El progreso usa acciones normales del juego:

- ganar Energy;
- comprar upgrades;
- descubrir criaturas nuevas;
- alcanzar niveles de bioma;
- completar Ascension;
- gastar Stardust realmente en Cosmic Upgrades.

Al completar una misión aparece `READY TO CLAIM`. La recompensa no se entrega automáticamente: el jugador debe abrir `QUESTS` y pulsar `CLAIM`. El servidor vuelve a validar el slot, progreso y estado claimed, y guarda inmediatamente mediante `UpdateAsync`.

Las misiones se renuevan al cambiar el día UTC. La selección es determinista por jugador y día, se guarda durante la carga y un único scheduler del servidor actualiza a los jugadores que permanezcan conectados durante el cambio UTC.

Los ocho Long-Term Goals no se reinician. Sus recompensas también requieren claim manual y sólo pueden obtenerse una vez. `HighestUpgradeLevelReached` conserva el nivel histórico aunque una Ascension reinicie `UpgradeLevel`.

## Visuales de los biomas

### Barren Planet

Empieza con terreno seco y roca. Los primeros upgrades añaden un generador pequeño, un árbol resistente, minerales y un reactor compacto.

### Verdant Planet

El nivel 5 transforma el terreno en césped. Los siguientes upgrades añaden jardines, flores, árboles variados y fuentes de vitalidad.

### Crystal Planet

El nivel 10 transforma terreno y Core a una paleta mineral. Después aparecen depósitos, agujas, conductos y respiraderos luminosos.

### Tech Planet

El nivel 15 convierte la superficie en una base tecnológica. Se añaden plataformas, líneas de plasma, una forja, relés y el reactor final.

Los visuales se crean bajo el modelo del planeta propietario. Cada constructor es idempotente y usa geometría nativa ligera. Al cargar un nivel, `PlanetService` reproduce en orden los visuales 1 hasta `UpgradeLevel`.

## Modificar el balance

Abre:

```text
src/shared/UpgradeConfig.luau
```

Cada entrada contiene:

```luau
{
	Level = 11,
	Name = "Prism Deposits",
	Cost = 750_000,
	EnergyPerSecond = 650,
	EnergyPerInteraction = 55,
	Biome = "Crystal",
	VisualId = "PrismDeposits",
	Description = "...",
}
```

Para reajustar el balance, modifica solamente `Cost`, `EnergyPerSecond` y `EnergyPerInteraction` en ese archivo. No hay precios duplicados en la lógica de servidor.

## Añadir otro upgrade posteriormente

1. Añade una entrada consecutiva al final de `upgrades` en `UpgradeConfig.luau`.
2. Declara nivel, nombre, costo, estadísticas, bioma, `VisualId` y descripción.
3. Añade un constructor ligero para ese `VisualId` en la tabla `visualBuilders` de `PlanetService.luau`.
4. Si inicia un bioma nuevo, añade su definición a `biomes` y declara `UnlocksBiome` en el upgrade anterior.
5. Construye el proyecto con Rojo y prueba compra, restauración y UI.

## Persistencia

DataStore:

```text
BuildATinyPlanet_PlayerData_v1
```

Clave:

```text
Player_<UserId>
```

Schema:

```luau
{
	SchemaVersion = 4,
	Energy = 0,
	UpgradeLevel = 0,
	TotalEnergyEarned = 0,
	DiscoveredCreatures = {
		["dustling"] = true,
	},
	Stardust = 0,
	AscensionCount = 0,
	HighestUpgradeLevelReached = 0,
	PermanentUpgrades = {
		CosmicEfficiency = 0,
		CoreResonance = 0,
		CreatureMagnetism = 0,
		RareSignal = 0,
	},
	DailyQuestDay = 0,
	DailyQuests = {},
	DailyQuestProgress = {},
	DailyQuestClaimed = {},
	CompletedGoals = {},
	ClaimedGoals = {},
}
```

La migración explícita de Schema 1 a Schema 2 conserva `Energy`, `UpgradeLevel` y `TotalEnergyEarned`, y añade una colección vacía. Schema 2 a Schema 3 añade Ascension. Schema 3 a Schema 4 conserva absolutamente todos los campos anteriores y añade quests/goals.

Para perfiles Schema 3, `HighestUpgradeLevelReached` empieza en el nivel actual. Si `AscensionCount > 0`, se infiere de forma segura nivel 20 porque completar una Ascension ya requería ese nivel. Las criaturas y AscensionCount permiten reconocer goals históricos sin inventar datos.

Los IDs de criaturas se validan contra `CreatureConfig`. Las mejoras permanentes se validan contra `AscensionConfig`, sus niveles se limitan entre 0 y 5 y las claves desconocidas se descartan.

Se usa `UpdateAsync`, sanitización, tres intentos con backoff, bloqueo de sesión, autosave aproximado cada 90 segundos, `PlayerRemoving` y `BindToClose`.

## Probar DataStore en Studio

La experiencia debe estar publicada:

1. En Roblox Studio abre **File → Publish to Roblox As...**.
2. Publica preferiblemente una experiencia privada de prueba.
3. Abre **File → Experience Settings...**.
4. Selecciona **Security**.
5. Activa **Enable Studio Access to API Services**.
6. Pulsa **Save**.

Studio comparte el DataStore de la experiencia publicada. No hagas pruebas destructivas en una experiencia pública activa.

## Probar quests, criaturas y Ascension

1. Ejecuta `rojo serve default.project.json`.
2. Conecta el plugin Rojo.
3. Abre **View → Output**.
4. Pulsa **Play**.
5. Espera a que termine `Loading Planet...`.
6. Pulsa `T` una vez para recibir 3,000,000,000 Energy desde el servidor.
7. Compra los upgrades en orden.
8. Observa las transiciones al comprar los niveles 5, 10 y 15.
9. Abre `QUESTS` y comprueba que existen exactamente tres Daily Missions y ocho Long-Term Goals.
10. Compra upgrades y observa el progreso de `BuyUpgrades` y `ReachUpgradeLevel`.
11. Pulsa `Y`, descubre una criatura y comprueba `DiscoverCreatures`.
12. Reclama una misión completa; confirma `CLAIMED`, la recompensa y el guardado en Output.
13. En nivel 20 abre Ascension y pulsa `ASCEND` → `ARE YOU SURE?`.
14. Confirma progreso de `Ascend`, planeta nivel 0 y colección intacta.
15. Compra un Cosmic Upgrade y comprueba `SpendStardust` si esa misión está activa.
16. Reclama un Long-Term Goal disponible.
17. Pulsa **Stop → Play** y comprueba misiones, progreso, claims y goals.

## Modo temporal de pruebas

En Studio, `T` concede 3,000,000,000 Energy, `Y` solicita un intento inmediato de spawn de criatura y `R` reinicia el perfil persistente completo.

- La cantidad está fijada por el servidor.
- El cliente no envía cantidades.
- La Energy pasa por `PlayerDataService` y se comporta como Energy normal.
- La criatura de prueba la decide el servidor con disponibilidad, pesos y límite normales.
- El cliente no envía un ID ni una rareza.
- `R` también reinicia Stardust, AscensionCount y las cuatro mejoras permanentes.
- `R` reinicia también HighestUpgradeLevelReached, quests y goals, y genera tres misiones del día UTC actual.
- Ambos scripts terminan inmediatamente cuando `RunService:IsStudio()` es falso.

Elimina juntos los dos archivos `TEMP_StudioEnergyTest` cuando termine el balance.

## Límites actuales

- El balance es una primera curva y necesita observación con sesiones reales.
- No existe ganancia offline.
- Un bloqueo abandonado puede tardar hasta cinco minutos en expirar.
- DataStore real debe probarse manualmente en Studio.
- El RNG normal puede requerir varios intentos para mostrar criaturas Rare o Legendary.
- Las criaturas usan trayectos rectos cortos; no emplean pathfinding.
- Criaturas activas y timers se reinician al salir, intencionalmente.
- Los bonus de Energy se redondean hacia abajo al entero final.
- La rotación diaria ocurre a las 00:00 UTC, no a medianoche local.
