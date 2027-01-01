# Canonical Lore & Main Story Structure (`docs/LORE.md`)

> **Editorial policy:** This document strictly separates:
> - **Verified Canon** — supported by preserved ECO update records, official press archives, and community preservation summaries (ECO Archive / wiki references).
> - **Unresolved / Needs Primary-Source Verification** — details that must be confirmed against original Japanese quest scripts (`SagaScript/`), client `quest.csv`, or ECO Archive transcripts **before** writing English story dialogue.
> - **Adaptation Notes** — how Eco-Reborn handles solo play and Possession without inventing unsupported canon.

---

## 1. World Cosmology & History (Verified Canon)

- **Acronia (アクロニア):** The primary world where ECO takes place — a post-apocalyptic future Earth whose ancient, technologically advanced human civilization (ancestors of the Emil) exhausted the planet's natural resources.
- **The Dimensional Breach & Collapse:** To harvest energy and survive, the ancient civilization constructed colossal transit structures: a **Sky Tower** reaching upward and an **Infinite Corridor** delving downward. Breaching these boundaries connected three isolated parallel planes of existence, causing catastrophic collapse, loss of ancient knowledge, and fractured reality.
- **The Three Realms:**
  - **Titania World (タイタニア世界):** The celestial/sky realm above Acronia.
  - **Emil World (エミル世界 / Acronia):** The middle mortal realm.
  - **Dominion World (ドミニオン世界):** The subterranean/underworld realm below Acronia.
- **Four Nations & Acropolis Armistice:** Following the collapse, surviving Emil kingdoms in the North, South, East, and West fought prolonged civil wars before reaching an armistice. **Acropolis City** (Up Town / Down Town) sits at the center of Acronia as a jointly governed neutral hub where Emil, Titania, and Dominion adventurers coexist.

---

## 2. Playable Races & Key Factions (Verified Canon)

| Race | Role & Origin | Representative NPC |
|---|---|---|
| **Emil (エミル)** | Human descendants of the ancient civilization; adaptable inhabitants rebuilding Acronia. | Marcia |
| **Titania (タイタニア)** | Celestial/angelic beings from the upper realm; magic-aligned, revering order/destiny. | Titus |
| **Dominion (ドミニオン)** | Demonic/underworld beings tied to the lower realm; fiercely independent and combative. | Belial |
| **D.E.M. (Dignified Emperor Machine)** | Ancient automated mechanical race whose systems went rogue during dimensional erosion. Added as a playable race in **SAGA 10**. | LILI |

---

## 3. Key Story Characters & Locations (Verified Canon, Partial Detail)

- **Emil:** Human boy central to the main storyline; encounters a critical fate involving his life/soul during the mid-to-late arcs.
- **Tita:** Emil's childhood friend; linked to a major turning point in which reviving Emil scatters/jeopardizes Tita's heart/soul.
- **Tiny:** Iconic mascot and early guide whose true connection to the world's mysteries unfolds gradually through the chronicle.
- **Luluye / Lili:** Recurring characters involved in the rescue/investigation arcs around Emil, Tita, and El Ciel.
- **Key Locations:** Acropolis City (Up Town hub), the Four Nations (Fareast, Iron South, Northern Kingdom, Morg), Tonka Island, El Ciel / Titania World, Dominion World, the Infinite Corridor (Mugen Kairo), and the **Ancient Ark** (accessible via Northern Promenade; ancient knowledge repository central to later story chapters).

---

## 4. Possession (憑依) — Historical & Lore Role

- **Original ECO role (Verified Canon):** Possession allowed an adventurer to project their soul/essence into another player's weapon, armor, or accessory slot—sharing stats, skills, and combat experience even while offline. Thematically, it reflected the permeable boundaries between physical form, soul, and parallel realms created by the Collapse, symbolizing interdependence across Emil, Titania, and Dominion peoples.
- **Eco-Reborn Adaptation Note:** **Possession gameplay is removed** (no equipping/riding another character). Existing server packets keep possession fields empty (`HyouiTarget = u32::MAX`, `HyouiPart = 255`) and safely refuse possession requests. However, **references to Possession as a historical/metaphysical phenomenon in the world's lore and past era are preserved** when translating relevant dialogue or archive notes.

---

## 5. Main Story Chapter Structure (SAGA 0–18 & Chronicle Finale)

| Era / Chapter | Japanese Title | English Title (Working / Literal) | Verified Scope / Highlights |
|---|---|---|---|
| **SAGA 0** | アクロニアの鼓動 | *Rumble of Acronia* | Prologue / open beta; core Emil starting area & Acropolis foundation |
| **SAGA 1** | 白き大地と無限の回廊 | *White Land and Infinite Corridor* | Northern Kingdom & Infinite Corridor foundation |
| **SAGA 2** | 黎明を駆けるもの | *Runners of Dawn* | Official launch; Iron South & Expert 2nd jobs |
| **SAGA 3** | 豊穣の国と闇の城 | *Country of Abundance and Castle of Darkness* | Far East region & Castle areas |
| **SAGA 4** | 興国の風 | *Winds of the Nation* | Morg region; quest/synthesis framework |
| **SAGA 5** | 創生と伝承の島 | *Island of Genesis and Lore* | Tonka Island; airship/machinery elements |
| **SAGA 6** | 新生の扉 | *Door of Rebirth* | Major early-game revamp; main-story integration ramps up |
| **SAGA 7** | 遥かなる水の郷 | *Faraway Water Village* | Water-themed regions & dungeons |
| **SAGA 8** | 戦歌の大地 | *Land of Battle Songs* | Titania/Dominion conflict expansion |
| **SAGA 9** | 悠久の楽園 | *Timeless Paradise* | Paradise-themed zones & advanced features |
| **SAGA 10** | 偽りの神と機械の記憶 | *False Gods and Machine Memories* | Playable **D.E.M.** race & ancient machine lore |
| **SAGA 11** | 覚醒の刻 | *Hour of Awakening* | Higher-tier powers, skills, and world expansion |
| **SAGA 12** | 蘇る鼓動と天空の守護者 | *Reviving Heartbeat and Guardian of the Sky* | Flying gardens/castles & aerial guardians |
| **SAGA 13** | 拓かれる大地 | *Pioneered Land* | Frontier exploration & map expansion |
| **SAGA 14** | 深緑の扉 | *Door of Deep Green* | Deep forest realm & story progression |
| **SAGA 15** | 永遠の絆 | *Eternal Bonds* | Main chronicle continuation |
| **SAGA 16** | 氷の女王の追憶 | *Memories of the Ice Queen* | Main chronicle continuation |
| **SAGA 17** | 太古の封印と無窮の檻 | *Ancient Seal and Endless Cage* | Main chronicle continuation |
| **SAGA 18** | 錆色の蜃気楼 | *Rust on Mirage* | Aug 2013; final update using the "SAGA" label; deep Infinite Corridor content |
| **Post-SAGA (2014–2016)** | *(Partner / Reboot / 「君と歩く道」 era)* | *Path Walking With You* (working) | Narrative reboot / Partner & EX chapter expansions (*exact subtitles unresolved — see §6*) |
| **Finale Pt. 1 (2017-03-23)** | クロニクルアップデート 決戦～破滅の黄風～ | *Decisive Battle: Yellow Wind of Ruin* | Climax arc & Another Ending epilogue lead-in |
| **Finale Pt. 2 (2017-05-25)** | 決戦～つなぐ想い～ | *Decisive Battle: Connecting Feelings* | Final major update; main story conclusion |
| **Service Close (2017-08-31)** | — | — | Final official Japanese client version (`eco.exe` v1.239.0.1) |

---

## 6. Opening Story Vertical Slice Anchor (Phase 1)

- **Technical test maps vs. canonical story locations:**
  - `20013003.map` (GM/start room) and `10023000.map` (Acropolis Up Town hub) are currently used as **technical test maps** for Phase 0B source validation (`serve-map` default args). `20013003.map` is **not** a canonical opening-story map, and spawning directly into `10023000.map` bypasses the original prologue/tutorial flow.
- **Verified opening canon (preserved tutorial & press records):**
  - **Tita prologue:** New characters begin in the prologue sequence (crater/control room/burning room using a Salamander Marionette past DEM units) with **Tita**.
  - **Masha's Airship tutorial hub:** Offered by **Emil** — talk to **Masha**, visit her pink squirrel for *Failure Compound*, receive *Biscuits* and *Fruit Juice*, interact with **Emil**, the Pink Vending Machine, and hub NPCs, then receive the starter gift box (**Acropolis Pass** and initial gear) before entering **Acropolis Uptown**.
  - **Tiny Island & Fareast:** **Tiny Island** serves as a beginner/service hub (tutorial flow shifted across updates), while **Fareast** (Far East Road / Fareast City, ~Lv. 10+) hosts later progression including the **Airship Craftsman (飛空艇職人)** Flying Garden chain.
- **Boundary for Phase 1 implementation:** The vertical slice must demonstrate **NPC conversation → quest acceptance → combat encounter → reward → map transition → save/load** on canonical opening locations (never mislabeling `20013003.map` as story canon).
- **Unresolved before writing English dialogue (`[BLOCKED ON PHASE 0A for client table export]`):** Do **not** invent placeholder lore dialogue as canon. Verify the exact 2017-08-31 client opening route (Masha's Airship vs. Tiny Island vs. Fareast entry for brand-new characters), map IDs, NPC IDs, quest ID (existing `quest.rs` fixture `10000001` is an unconfirmed SagaECO test reference), target monster, reward, and Japanese dialogue lines against primary `eco_jp` tables (`quest.csv` / `text`), `research/SagaECO`, or ECO Archive transcripts.

---

## 7. Unresolved Details (Must Verify Before Writing Story Dialogue)

Do **not** invent dialogue or plot beats for any item below until checked against primary Japanese sources (ECO Archive, preserved developer notes, client `quest.csv`, or SagaECO `SagaScript/`):

1. **Exact quest-ID chains and prerequisites** for SAGA 6–18 and the *Path Walking With You* (君と歩く道) storyline, cross-referenced against what exists in the 2017-08-31 `eco_jp` tables.
2. **2014–2016 update/chapter subtitles and chronological order** between SAGA 18 (Aug 2013) and Finale Pt. 1 (Mar 2017).
3. **Exact plot details and verbatim dialogue** for SAGA 15 (*Eternal Bonds*), SAGA 16 (*Memories of the Ice Queen*), SAGA 17 (*Ancient Seal and Endless Cage*), SAGA 18 (*Rust on Mirage*), and the two 2017 *Decisive Battle* updates (including Another Ending variants).
4. **Canonical character biographies and scene order** for Emil, Tita, Tiny, Luluye, Lili, and regional faction leaders across both original SAGA scripts and the post-SAGA reboot.
5. **Exact distinction between SagaECO's Traditional Chinese scripts** (community server snapshot, earlier than 2017) **and the 2017-08-31 Japanese finale content** (which SagaECO lacks and must be reconstructed strictly from verified client tables / preserved ECO Archive transcripts).
6. **Possession lore references** inside specific NPC scripts so removal of Possession gameplay never breaks quest conditions or deletes valid historical lore lines.

---

## 8. Source References

- **Local repository:** [offline/docs/RESTORATION-PLAN.md](../offline/docs/RESTORATION-PLAN.md), [offline/translations/](../offline/translations/).
- **Japanese / global press & archival records:** Official ECO update records preserved in *4Gamer*, *Dengeki Online*, *Impress Game Watch*, Japanese/English Wikipedia *Emil Chronicle Online* articles, Namuwiki ECO SAGA chronology, and community ECO wiki/archive summaries (*extrem.ne.jp*, *fc2* ECO story archives).
- **Pending primary sources (not yet imported locally):** Full ECO Archive dialogue transcripts, authorized `research/SagaECO` `SagaScript/` & `Quests/` snapshot, and exported 2017-08-31 `eco_jp` `quest.csv` / table text (paused until client baseline is established).
