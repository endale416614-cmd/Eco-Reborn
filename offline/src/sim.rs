//! Phase 0B source-side simulation foundations.
//!
//! Provides a fixed-timestep tick accumulator, a party-ready actor registry,
//! generic targeting/threat tables, and a 4-slot party roster (1 protagonist +
//! up to 3 AI companions). Deliberately defines NO wire packet layouts; real
//! client packet integration remains gated behind Phase 0A verification.

#![allow(dead_code)] // Staged Phase 0B interfaces wired progressively in Phases 0B–2.

use crate::map::PLAYER_ACTOR_ID;
use std::collections::BTreeMap;
use std::time::Duration;

/// Fixed simulation step for the loopback map service (10 Hz).
pub const TICK_INTERVAL: Duration = Duration::from_millis(100);

/// Maximum number of AI companions accompanying the protagonist.
pub const MAX_COMPANIONS: usize = 3;

/// Maximum ticks processed in a single catch-up call to avoid runaway stalls.
const MAX_TICKS_PER_STEP: u64 = 10;

/// Opaque runtime actor identifier, distinct from persistent SQLite character IDs.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct ActorId(pub u32);

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ActorKind {
    Player,
    Companion,
    Monster,
    Npc,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Faction {
    Party,
    Hostile,
    Neutral,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Vitals {
    pub hp: u32,
    pub max_hp: u32,
    pub mp: u32,
    pub max_mp: u32,
    pub sp: u32,
    pub max_sp: u32,
}

impl Vitals {
    pub fn is_downed(self) -> bool {
        self.hp == 0
    }
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ActorState {
    pub id: ActorId,
    pub kind: ActorKind,
    pub faction: Faction,
    pub map_id: u32,
    pub x: u8,
    pub y: u8,
    pub direction: u8,
    pub vitals: Option<Vitals>,
}

/// Manages runtime actors for the map simulation.
///
/// Reserves `PLAYER_ACTOR_ID` for the protagonist and deterministically
/// allocates IDs above it for companions, monsters, and NPCs.
pub struct ActorRegistry {
    next_id: u32,
    actors: BTreeMap<ActorId, ActorState>,
}

impl Default for ActorRegistry {
    fn default() -> Self {
        Self::new()
    }
}

impl ActorRegistry {
    pub fn new() -> Self {
        Self {
            next_id: PLAYER_ACTOR_ID + 1,
            actors: BTreeMap::new(),
        }
    }

    pub fn insert_player(
        &mut self,
        map_id: u32,
        x: u8,
        y: u8,
        direction: u8,
        vitals: Option<Vitals>,
    ) -> ActorId {
        let id = ActorId(PLAYER_ACTOR_ID);
        self.actors.insert(
            id,
            ActorState {
                id,
                kind: ActorKind::Player,
                faction: Faction::Party,
                map_id,
                x,
                y,
                direction,
                vitals,
            },
        );
        id
    }

    pub fn spawn(
        &mut self,
        kind: ActorKind,
        faction: Faction,
        map_id: u32,
        x: u8,
        y: u8,
        direction: u8,
        vitals: Option<Vitals>,
    ) -> Option<ActorId> {
        if kind == ActorKind::Player {
            return None;
        }
        let id_value = self.next_id;
        self.next_id = self.next_id.checked_add(1)?;
        let id = ActorId(id_value);
        self.actors.insert(
            id,
            ActorState {
                id,
                kind,
                faction,
                map_id,
                x,
                y,
                direction,
                vitals,
            },
        );
        Some(id)
    }

    pub fn get(&self, id: ActorId) -> Option<&ActorState> {
        self.actors.get(&id)
    }

    pub fn get_mut(&mut self, id: ActorId) -> Option<&mut ActorState> {
        self.actors.get_mut(&id)
    }

    pub fn remove(&mut self, id: ActorId) -> Option<ActorState> {
        self.actors.remove(&id)
    }

    pub fn len(&self) -> usize {
        self.actors.len()
    }

    pub fn is_empty(&self) -> bool {
        self.actors.is_empty()
    }
}

/// Generic target for attacks, skills, heals, and AI directives.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum TargetRef {
    Actor(ActorId),
    Ground { map_id: u32, x: u8, y: u8 },
}

/// Per-monster threat table keyed by opaque `ActorId`, accommodating solo play
/// and 4-person AI parties identically.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct ThreatTable {
    entries: BTreeMap<ActorId, u64>,
}

impl ThreatTable {
    pub fn add_threat(&mut self, actor: ActorId, amount: u64) {
        if amount == 0 {
            return;
        }
        let entry = self.entries.entry(actor).or_insert(0);
        *entry = entry.saturating_add(amount);
    }

    /// Returns the actor with the highest threat (lowest `ActorId` breaks ties).
    pub fn top_target(&self) -> Option<ActorId> {
        self.entries
            .iter()
            .max_by(|(id_a, threat_a), (id_b, threat_b)| {
                threat_a.cmp(threat_b).then_with(|| id_b.cmp(id_a))
            })
            .map(|(&id, _)| id)
    }

    pub fn remove_actor(&mut self, actor: ActorId) {
        self.entries.remove(&actor);
    }

    pub fn clear(&mut self) {
        self.entries.clear();
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum PartyTactic {
    Focus,
    Defensive,
    Aggressive,
    Regroup,
}

/// Fixed 4-slot party roster: protagonist leader plus up to 3 AI companions.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct PartyState {
    pub leader: ActorId,
    pub companions: [Option<ActorId>; MAX_COMPANIONS],
    pub tactic: PartyTactic,
}

impl PartyState {
    pub fn new_solo(leader: ActorId) -> Self {
        Self {
            leader,
            companions: [None; MAX_COMPANIONS],
            tactic: PartyTactic::Defensive,
        }
    }

    /// Adds a companion to the first empty slot. Returns `false` if already
    /// present, equal to the leader, or the 4-person party is full.
    pub fn add_companion(&mut self, companion: ActorId) -> bool {
        if companion == self.leader || self.companions.contains(&Some(companion)) {
            return false;
        }
        if let Some(slot) = self.companions.iter_mut().find(|slot| slot.is_none()) {
            *slot = Some(companion);
            true
        } else {
            false
        }
    }

    pub fn remove_companion(&mut self, companion: ActorId) -> bool {
        if let Some(slot) = self
            .companions
            .iter_mut()
            .find(|slot| **slot == Some(companion))
        {
            *slot = None;
            true
        } else {
            false
        }
    }

    pub fn members(&self) -> Vec<ActorId> {
        let mut out = Vec::with_capacity(1 + MAX_COMPANIONS);
        out.push(self.leader);
        for companion in self.companions.iter().flatten() {
            out.push(*companion);
        }
        out
    }

    pub fn active_count(&self) -> usize {
        1 + self.companions.iter().filter(|slot| slot.is_some()).count()
    }
}

/// Fixed-timestep map simulation core (source-side foundation).
pub struct Simulation {
    tick_count: u64,
    accumulated: Duration,
    pub actors: ActorRegistry,
    pub party: Option<PartyState>,
    pub threats: BTreeMap<ActorId, ThreatTable>,
}

impl Default for Simulation {
    fn default() -> Self {
        Self::new()
    }
}

impl Simulation {
    pub fn new() -> Self {
        Self {
            tick_count: 0,
            accumulated: Duration::ZERO,
            actors: ActorRegistry::new(),
            party: None,
            threats: BTreeMap::new(),
        }
    }

    pub fn tick_count(&self) -> u64 {
        self.tick_count
    }

    /// Clears all session-scoped runtime state (actors, party, threat tables)
    /// while preserving the monotonic simulation tick counter.
    pub fn reset_session(&mut self) {
        self.actors = ActorRegistry::new();
        self.party = None;
        self.threats.clear();
    }

    /// Initializes a clean single-player session for the authenticated
    /// protagonist, wiping any prior actors, companions, or threat entries.
    pub fn enter_character(
        &mut self,
        map_id: u32,
        x: u8,
        y: u8,
        direction: u8,
        vitals: Option<Vitals>,
    ) -> ActorId {
        self.reset_session();
        let leader = self
            .actors
            .insert_player(map_id, x, y, direction, vitals);
        self.party = Some(PartyState::new_solo(leader));
        leader
    }

    /// Keeps the active protagonist actor's map/position/direction in sync.
    pub fn sync_player_position(&mut self, map_id: u32, x: u8, y: u8, direction: u8) {
        if let Some(actor) = self.actors.get_mut(ActorId(PLAYER_ACTOR_ID)) {
            actor.map_id = map_id;
            actor.x = x;
            actor.y = y;
            actor.direction = direction;
        }
    }

    /// Advances the fixed-timestep accumulator by `dt` and returns how many
    /// simulation ticks fired (capped at `MAX_TICKS_PER_STEP` per call).
    pub fn step(&mut self, dt: Duration) -> u64 {
        self.accumulated = self.accumulated.saturating_add(dt);
        let mut fired = 0u64;
        while self.accumulated >= TICK_INTERVAL && fired < MAX_TICKS_PER_STEP {
            self.accumulated -= TICK_INTERVAL;
            self.tick_count = self.tick_count.saturating_add(1);
            fired += 1;
        }
        if fired == MAX_TICKS_PER_STEP && self.accumulated >= TICK_INTERVAL {
            self.accumulated = Duration::ZERO;
        }
        fired
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn fixed_timestep_accumulates_and_caps_catchup() {
        let mut sim = Simulation::new();
        assert_eq!(sim.step(Duration::from_millis(40)), 0);
        assert_eq!(sim.step(Duration::from_millis(60)), 1);
        assert_eq!(sim.tick_count(), 1);
        assert_eq!(sim.step(Duration::from_millis(250)), 2);
        assert_eq!(sim.tick_count(), 3);
        assert_eq!(sim.step(Duration::from_secs(5)), MAX_TICKS_PER_STEP);
        assert_eq!(sim.tick_count(), 3 + MAX_TICKS_PER_STEP);
        assert_eq!(sim.step(Duration::from_millis(50)), 0);
    }

    #[test]
    fn actor_registry_reserves_player_id_and_manages_actors() {
        let mut registry = ActorRegistry::new();
        let vitals = Vitals {
            hp: 100,
            max_hp: 100,
            mp: 50,
            max_mp: 50,
            sp: 40,
            max_sp: 40,
        };
        assert!(!vitals.is_downed());
        let player = registry.insert_player(10023000, 130, 139, 4, Some(vitals));
        assert_eq!(player, ActorId(PLAYER_ACTOR_ID));
        assert!(registry
            .spawn(
                ActorKind::Player,
                Faction::Party,
                10023000,
                130,
                139,
                0,
                None
            )
            .is_none());
        let mob = registry
            .spawn(
                ActorKind::Monster,
                Faction::Hostile,
                10023000,
                132,
                140,
                0,
                Some(Vitals {
                    hp: 0,
                    ..vitals
                }),
            )
            .unwrap();
        assert_ne!(mob, player);
        assert!(registry.get(mob).unwrap().vitals.unwrap().is_downed());
        assert_eq!(registry.len(), 2);
        registry.remove(mob).unwrap();
        assert_eq!(registry.len(), 1);
        assert!(!registry.is_empty());
    }

    #[test]
    fn threat_table_orders_breaks_ties_and_cleans_up() {
        let mut table = ThreatTable::default();
        let leader = ActorId(PLAYER_ACTOR_ID);
        let ally_a = ActorId(PLAYER_ACTOR_ID + 1);
        let ally_b = ActorId(PLAYER_ACTOR_ID + 2);
        assert_eq!(table.top_target(), None);
        table.add_threat(leader, 0);
        assert_eq!(table.top_target(), None);
        table.add_threat(ally_b, 50);
        table.add_threat(ally_a, 50);
        assert_eq!(table.top_target(), Some(ally_a));
        table.add_threat(leader, 80);
        assert_eq!(table.top_target(), Some(leader));
        table.remove_actor(leader);
        assert_eq!(table.top_target(), Some(ally_a));
        table.clear();
        assert_eq!(table.top_target(), None);
    }

    #[test]
    fn party_state_enforces_four_slots_and_deduplicates() {
        let leader = ActorId(PLAYER_ACTOR_ID);
        let c1 = ActorId(PLAYER_ACTOR_ID + 1);
        let c2 = ActorId(PLAYER_ACTOR_ID + 2);
        let c3 = ActorId(PLAYER_ACTOR_ID + 3);
        let c4 = ActorId(PLAYER_ACTOR_ID + 4);
        let mut party = PartyState::new_solo(leader);
        assert_eq!(party.active_count(), 1);
        assert_eq!(party.members(), vec![leader]);
        assert!(!party.add_companion(leader));
        assert!(party.add_companion(c1));
        assert!(!party.add_companion(c1));
        assert!(party.add_companion(c2));
        assert!(party.add_companion(c3));
        assert!(!party.add_companion(c4));
        assert_eq!(party.active_count(), 4);
        assert_eq!(party.members(), vec![leader, c1, c2, c3]);
        assert!(party.remove_companion(c2));
        assert!(!party.remove_companion(c2));
        assert!(party.add_companion(c4));
        assert_eq!(party.members(), vec![leader, c1, c4, c3]);
    }

    #[test]
    fn session_reset_and_reentry_clear_stale_actors_party_and_threats() {
        let mut sim = Simulation::new();
        let ticks = sim.step(Duration::from_millis(250));
        assert_eq!(ticks, 2);

        let leader = sim.enter_character(20_013_003, 63, 58, 0, None);
        let ally = sim
            .actors
            .spawn(ActorKind::Companion, Faction::Party, 20_013_003, 62, 58, 0, None)
            .unwrap();
        let mob = sim
            .actors
            .spawn(ActorKind::Monster, Faction::Hostile, 20_013_003, 61, 60, 0, None)
            .unwrap();
        assert!(sim.party.as_mut().unwrap().add_companion(ally));
        sim.threats.entry(mob).or_default().add_threat(leader, 25);

        sim.sync_player_position(10_023_000, 130, 139, 4);
        let player = sim.actors.get(leader).unwrap();
        assert_eq!((player.map_id, player.x, player.y, player.direction), (10_023_000, 130, 139, 4));

        // Re-entering clears stale companion, monster, and threat entries.
        let reentered = sim.enter_character(10_023_000, 131, 139, 2, None);
        assert_eq!(reentered, leader);
        assert_eq!(sim.actors.len(), 1);
        assert!(sim.actors.get(ally).is_none());
        assert!(sim.actors.get(mob).is_none());
        assert!(sim.threats.is_empty());
        assert_eq!(sim.party.as_ref().unwrap().active_count(), 1);
        assert_eq!(sim.tick_count(), 2);

        // Full session reset leaves no active actors or party.
        sim.reset_session();
        assert!(sim.actors.is_empty());
        assert!(sim.party.is_none());
        assert!(sim.threats.is_empty());
        assert_eq!(sim.tick_count(), 2);
    }
}
