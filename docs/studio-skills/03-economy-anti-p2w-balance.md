# Playbook 03 — Fair Non-P2W Economy & 30-Hero Balance

## Community-Proven Progression Laws

1. **Zero P2W / Zero VIP / Zero Stamina:**
   - Never gate sweep/QoL features, heroes, skins, equipment slots, or runes behind real-money VIP tiers or stamina timers.
   - Every progression sink uses Coins/Gems earned cleanly from Campaign stages, Roguelite Endless floors, Boss Rush, and Offline World Boss kills.
2. **30-Hero Viability Curve:**
   - Classic early-game favorites (`Gus 1001`, `Sven 1003`, `Athy 1005`, `Rose 1042`) scale fairly into late chapters using `eff_star = maxf(float(star), 1.0 + minf(2.2, float(lv - 1) * 0.08))` in `SaveData.get_hero_stats()`.
3. **Account-Wide Shared Runes & Clean Gear:**
   - Runes in `equipped_runes` (`1..6`) empower **all 30 heroes simultaneously**, letting players experiment with off-meta fighters immediately without re-grinding base stats.
   - Keep Equipment strictly capped at 6 clear slots (`1 Weapon`, `3 Armor`, `2 Accessories`), meaningful `2/4/6` set bonuses (`equipset`), transparent Coin enhancement, and real ground `LootOrb` drops.
4. **Horizontal Replayability Over Stat Walls:**
   - Roguelite Endless Tower offers 3 randomized Blessings between floors (`Shadow Edge`, `Armor Breaker`, `Phantom Counter`, `Blood Siphon`, `Skill Haste`, `Crit Tempest`, `Twin Strike`, `Iron Shadow`) so skill builds decide deep floors.
5. **Save Preservation Guarantee:**
   - All schema upgrades keep backward compatibility (`schema_version`) and pass validated round-trip tests in `SaveData.export_save_json()` / `import_save_json()`.
