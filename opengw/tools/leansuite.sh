#!/bin/bash
# The lean suite: the short list of headless tests every seat runs the same way (lead, 2026-10-19; heavy.sh-ready 2026-10-28).
# usage: /usr/local/bin/heavy.sh bash leansuite.sh [-j N] <worktree> <cache> <outdir> [passes] [name...]
#   -j N (default 6): N tests at a time inside the one slot; the runs that share a profile key stay in order, one after another.
#   results.txt keeps the suite order; the total wall time is printed at the end.
#   One slot of heavy.sh holds the whole suite; each test runs through GRUN (default tools/grun.sh next to this script: private
#   HOME/XDG, 900s timeout, GRUN_TIMEOUT to change). Logs go to <outdir>/<name>.<pass>.log and one line per run to
#   <outdir>/results.txt: name, pass, rc, SCRIPT ERROR count, FAIL count, timeout yes/no, seconds. Name tests after [passes] to run only those; a name that is no row is an error (rc 2, nothing runs).
#   A run with a profile key (devtest, savetest 1 writes / 2 reads) needs a user dir shared by the runs of one pass, which grun.sh
#   does not take, so those runs start the engine the same way themselves under <outdir>/xdg-<key>.* (left in place).
#   Run passes one after another on one cache. Differences between passes that are expected: frame times (bodytest,
#   navtest) and real-time speeds (mntfollowtest); every run has --seed=7.
set -eu
j=6
[ "${1:-}" = -j ] && { j=${2:?}; shift 2; }
wt=${1:-}; cache=${2:-}; out=${3:-}
export OPENGW_WIKI=${OPENGW_WIKI:-${OPENGW_WIKI:-./cache/wiki}}  # fallback_test: the local wiki copy for the name install
shift 3 || true
passes=${1:-1}
shift || true
only=" $* "
[ -d "$wt" ] && [ -d "$cache" ] || { echo "usage: leansuite.sh [-j N] <worktree> <cache> <outdir> [passes] [name...]"; exit 2; }
GRUN=${GRUN:-$(dirname "${BASH_SOURCE[0]}")/grun.sh}
G=${GODOT:-godot}
mkdir -p "$out"
ALL_MODS=$(ls "$wt/opengw/godot/modules" | paste -sd, -)  # every module there is (bootall)
# name | profile | args. Added 2026-10-28: rulesdump (rules_dump.gd --check: passes only when every census row says
# differ 0; it writes nothing), manifest_test (module.json format), knobs_test (the constants table: a row per knob id, lo <= hi, value within), spool (the request spool, Rig, in-game commands and packages: tests/spool_test.gd), quitlint, namecheck and fmt_check (python, no engine). A run with a profile key gets a fresh user dir, shared by the runs with the same key in a
# pass (savetest 1 writes, 2 reads). The lead's list first, then build-impl2's (2026-10-19; its --reconvert step is
# left out: it takes two heavy slots).
# GG (author 11-24, the GG run 146 -> 161 -> 145; coordinator): out of the suite, each for its reason:
#   demostagehop: it picks between tier 2's two stages and checks the seed's order (tier 2 is map161 alone).
#   demowaves162: map162 is parked; the waves test is an ordinary stage's (its exit box), so demowaves161 is the run's one (145 is the boss zone, loaded by demobosszone*).
#   demooutposthop: it needs an outpost stage and a no-outpost stage in one tier (map161 has an outpost; 160/162 are parked).
# cs/alone (author 11-30: the player loads in alone and takes a hero by its box): a bridge row whose test wants a hero from the first load says --hero (the launch's
#   row as if taken: hero_pick.gd heroes; demo.sh never passes it). The rows without it are the alone ones: democityheroes* (alone, Join, Leave, the size of 2) and demoalonehop.
SUITE="devtest|dev|--mods=devmenu --save --devtest
knobstest||--mods=knobs,devmenu --knobstest
devverbstest||--mods=devmenu --devverbstest
scenariotest||--zone=map148 --mods=foes,devmenu --scenariotest
reloadtest||--zone=map146 --mods=foes,devmenu --reloadtest
inspecttest||--zone=map146 --mods=foes,devmenu --inspecttest
foestest||--mods=foes --explore=160 --foestest=fight
energytest||--zone=map146 --energytest
memberarmortest||--zone=map146 --memberarmortest
armorstacktest||--zone=map146 --armorstacktest
starterarmortest||--zone=map146 --starterarmortest
ar5test||--mods=devmenu --zone=map146 --ar5test
foesoff|dev|--mods=devmenu --foesoff_test
creaturetest||--mods=foes --explore=160 --creaturetest
zonetest||--zone=map146 --zonetest
pathmeshtest||--zone=map146 --pathmeshtest
bootoff||--mods= --zone=map146 --zonetest
bootall||--mods=$ALL_MODS --zone=map146 --pathmeshtest
emotetest||--mods=heroes --zone=map146 --emotetest
herotest||--mods=heroes --zone=map148 --hops=map146 --herotest
skillpointtest||--zone=map148 --skillpointtest
healtest||--zone=map146 --healtest
em1gtest||--zone=map146 --em1gtest
savetest1|save|--save --savetest=1
savetest2|save|--save --savetest=2
userfiles1|sv5|--userfilestest=seed
userfiles2|sv5|--save --userfilestest=check
mntfollowtest||--mods=mounts,heroes --zone=map146 --mntfollowtest
flagtest||--mods=heroes --zone=map146 --flagtest
sittest||--zone=map146 --sittest
partysittest||--mods=heroes --zone=map146 --partysittest
surroundtest||--zone=map146 --surroundtest
rangedtest||--mods=heroes --zone=map146 --rangedtest
bodytest||--zone=map146 --bodytest
navtest||--zone=map146 --navtest
condtest||--zone=map146 --condtest
dodgetest||--zone=map146 --dodgetest
spellfxtest||--zone=map146 --spellfxtest
stresstest||--zone=map146 --stresstest=40 --stressframes=120
aggrotest||--mods=heroes --zone=map146 --aggrotest
movetest||--zone=map146 --spawn=8674,-4700 --movetest
targettest||--zone=map146 --targettest
nexttargettest||--zone=map146 --spawn=8674,-4700 --nexttargettest
interrupttest||--zone=map146 --interrupttest
skillrangetest||--mods=heroes --zone=map146 --skillrangetest
rangetest||--mods=heroes --zone=map146 --rangetest
aftercasttest||--mods=heroes --zone=map146 --aftercasttest
casttest||--mods=heroes --zone=map146 --casttest
regentest||--zone=map146 --regentest
swingtest||--mods=heroes --zone=map146 --swingtest
missfailtest||--zone=map146 --missfailtest
aggro2test||--zone=map146 --aggro2test
presearingtest||--zone=map146 --presearingtest
allskilltest||--zone=map146 --spawn=8674,-4700 --allskilltest
bowshottest||--zone=map146 --spawn=8674,-4700 --bowshottest
dptest||--zone=map146 --dptest
moraletest||--zone=map146 --moraletest
moralerechargetest||--zone=map146 --moralerechargetest
partymoraletest||--mods=heroes --zone=map148 --hops=map146 --partymoraletest
partydptest||--mods=heroes --zone=map148 --hops=map146 --partydptest
heroarmortest||--mods=heroes --zone=map148 --hops=map146 --heroarmortest
deathtest||--zone=map146 --deathtest
rulesdump||
manifest_test||
knobs_test||
quest_test||
cachelock_test||
cachelock_bad_test||
upgrades_test||
item_effects_test||
modtest||--zone=map146 --modtest
upgradetest||--zone=map146 --upgradetest
rv7test||--zone=map146 --rv7test
offhanditemtest||--zone=map146 --offhanditemtest
insigniatest||--zone=map146 --insigniatest
armorupgtest||--zone=map146 --armorupgtest
corpsecasttest||--zone=map146 --corpsecasttest
kd5test||--zone=map146 --kd5test
skillcasttest||--zone=map146 --skillcasttest
glyphtest||--zone=map146 --glyphtest
glyphrefundtest||--zone=map146 --glyphrefundtest
starterweapontest||--zone=map146 --starterweapontest
offhandtest||--zone=map146 --offhandtest
conditions_test||
players_test||
tables_test||
alforged_test||
demotest||--knob=boss_shrine=0 --mods=foes,heroes,bridge --zone=map146 --demotest --hero
demoboss||--knob=boss_shrine=0 --mods=foes,heroes,bridge --zone=map146 --demotest=boss --hero
demofull||--knob=foe_opening=0,boss_shrine=0 --mods=foes,heroes,bridge --zone=map146 --demotest=full --hero
demohero||--mods=foes,heroes,bridge --zone=map146 --demotest=hero --hero
demoherowar||--mods=foes,heroes,bridge --zone=map146 --demotest=herowar --hero
demoheroloss||--mods=foes,heroes,bridge,waves,chests --zone=map146 --knob=wave_hunt=0 --demotest=heroloss --hero
demoherostream||--mods=foes,heroes,bridge,chests --zone=map163 --demotest=herostream --hero
demostream||--mods=foes,heroes,bridge,waves,chests --zone=map146 --demotest=stream --hero
demohench||--mods=foes,heroes,bridge --zone=map146 --demotest=hench --hero
demoherobar||--mods=foes,heroes,bridge --zone=map146 --demotest=herobar --hero
demoherocast||--mods=foes,heroes,bridge --zone=map146 --demotest=herocast --hero
demoparty8||--mods=foes,heroes,bridge --zone=map146 --demotest=party8 --hero
demoprofession||--mods=foes,heroes,bridge --zone=map146 --demotest=profession --hero
demotrainer||--mods=foes,heroes,bridge --zone=map146 --demotest=trainer --hero
demoheropick||--mods=foes,heroes,bridge,chests --zone=map148 --demotest=heropick --hero
demoenergy||--mods=foes,heroes,bridge --zone=map146 --demotest=energy --hero
demoranged||--mods=foes,heroes,bridge --zone=map146 --demotest=ranged --hero
demofoesync||--knob=boss_shrine=0 --mods=foes,heroes,bridge --zone=map146 --demotest=foesync --hero
demofoehold||--mods=foes,heroes,bridge --zone=map146 --demotest=foehold --hero
demoidleturn||--mods=foes,heroes,bridge --zone=map146 --demotest=idleturn --hero
demostairedge||--mods=foes,heroes,bridge --zone=map146 --demotest=stairedge --hero
demostalefloor||--mods=foes,heroes,bridge --zone=map146 --demotest=stalefloor --hero
demosteerstale||--mods=foes,heroes,bridge --zone=map146 --demotest=steerstale --hero
demoboostborn||--mods=foes,heroes,bridge --zone=map146 --demotest=boostborn --hero
demoearner||--mods=foes,heroes,bridge,chests --zone=map146 --demotest=earner --hero
demoweapons||--knob=boss_shrine=0 --mods=foes,heroes,bridge,chests --zone=map146 --demotest=weapons --hero
demochests||--mods=foes,heroes,bridge,chests --zone=map146 --demotest=chests --hero
demoloot||--mods=foes,heroes,bridge,chests --zone=map146 --demotest=loot --hero
demolootspots||--mods=foes,heroes,bridge,chests --zone=map146 --demotest=lootspots --hero
demolootspots161||--mods=foes,heroes,bridge,chests --zone=map161 --demotest=lootspots --hero
demolootspots145||--mods=foes,heroes,bridge,chests --zone=map145 --demotest=lootspots --hero
demowarpgrant||--mods=foes,heroes,bridge,chests --zone=map146 --demotest=warp_grant --hero
democonsumables||--mods=foes,heroes,bridge,chests --zone=map146 --demotest=consumables --hero
demoupgradeapply||--mods=foes,heroes,bridge,chests --zone=map146 --demotest=upgradeapply --hero
demomerchant||--mods=foes,heroes,bridge,chests --zone=map148 --demotest=merchant --hero
demogamify||--mods=foes,heroes,bridge,chests --zone=map148 --demotest=gamify --hero
demog20||--mods=foes,heroes,bridge,chests --zone=map146 --demotest=g20 --hero
demomerchantoff||--mods=foes,heroes,bridge,chests --zone=map148 --knob=merchant_wire=0 --demotest=merchantoff --hero
demotomepage||--mods=foes,heroes,bridge,chests --zone=map146 --look=hero_03 --demotest=tomepage --hero
demotomeempty||--mods=foes,heroes,bridge,chests --zone=map146 --look=hero_02 --demotest=tomeempty --hero
demoskilltrainer||--mods=foes,heroes,bridge,chests --zone=map148 --look=hero_03 --demotest=skilltrainer --hero
demonpcplace148||--mods=foes,heroes,bridge,chests --zone=map148 --knob=merchant_wire=1,skill_trainer_wire=1 --demotest=npcplace --hero
demonpcplace163||--mods=foes,heroes,bridge,chests --zone=map163 --knob=merchant_wire=1,skill_trainer_wire=1 --demotest=npcplace --hero
demonpcplace164||--mods=foes,heroes,bridge,chests --zone=map164 --knob=merchant_wire=1,skill_trainer_wire=1 --demotest=npcplace --hero
demonpcplace165||--mods=foes,heroes,bridge,chests --zone=map165 --knob=merchant_wire=1,skill_trainer_wire=1 --demotest=npcplace --hero
demotraineroff148||--mods=foes,heroes,bridge,chests --zone=map148 --demotest=traineroff --hero
demotraineroff163||--mods=foes,heroes,bridge,chests --zone=map163 --demotest=traineroff --hero
demotraineroff165||--mods=foes,heroes,bridge,chests --zone=map165 --demotest=traineroff --hero
demoupgradeoff||--mods=foes,heroes,bridge,chests --zone=map146 --knob=apply_wire=0 --demotest=upgradeoff --hero
demoboxorder||--knob=boss_shrine=0 --mods=foes,heroes,bridge,chests,waves --zone=map146 --demotest=boxorder --hero
demofullbarboss||--knob=boss_shrine=0 --mods=foes,heroes,bridge,chests,waves --zone=map146 --demotest=fullbarboss --hero
demotomeknown||--knob=tome_cards=0 --mods=foes,heroes,bridge,chests --zone=map146 --look=hero_02 --demotest=tomeknown --hero
demoskillsmenu||--knob=boss_shrine=0 --mods=foes,heroes,bridge,waves --zone=map146 --timescale=4 --demotest=skillsmenu --hero
demoheroperrun||--mods=heroes,bridge --zone=map148 --timescale=4 --demotest=heroperrun --hero
demoboxdown||--knob=boss_shrine=0 --mods=foes,heroes,bridge,chests,waves --zone=map146 --demotest=bossdown --hero
demobagcarry||--knob=boss_shrine=0 --mods=foes,heroes,bridge,waves,chests --zone=map146 --timescale=4 --demotest=bagcarry --hero
demotomerows||--mods=foes,heroes,bridge,chests --zone=map146 --demotest=tomerows --hero
demoledger||--mods=foes,heroes,bridge,chests --zone=map146 --demotest=ledger --hero
demostarterelites||--mods=foes,heroes,bridge,chests --zone=map146 --demotest=starterelites --hero
demotomecap||--mods=foes,heroes,bridge,chests --zone=map146 --look=hero_02 --demotest=capsig --hero
democapledger||--mods=foes,heroes,bridge,chests --zone=map146 --look=hero_02 --demotest=capledger --hero
demoshrine||--mods=foes,heroes,bridge,waves --zone=map146 --demotest=shrine --hero
demoshrineclick||--mods=foes,heroes,bridge,waves --zone=map146 --demotest=shrineclick --hero
demoshrinequest||--mods=foes,heroes,bridge,waves,chests --zone=map146 --demotest=shrinequest --hero
demoshrinegate||--mods=foes,heroes,bridge,waves --zone=map161 --demotest=shrinegate --hero
demoshrinechance||--mods=foes,heroes,bridge,chests --zone=map146 --seed=26210 --demotest=shrinechance --hero
demoshrineblood||--mods=foes,heroes,bridge --zone=map146 --demotest=shrineblood --hero
demoshrinewaves||--mods=foes,heroes,bridge,waves --zone=map161 --demotest=shrineclick --hero
demotomeseeds||--knob=boss_shrine=0 --mods=foes,heroes,bridge,chests --zone=map146 --look=hero_02 --seed=26210 --demotest=tomeseeds --tomeseeds=26210,11656,3,5,7,9,12,21 --hero
demotomeseedsword||--knob=boss_shrine=0 --mods=foes,heroes,bridge,chests --zone=map146 --seed=26210 --demotest=tomeseeds --tomeseeds=26210,11656,3,5 --hero
demotail||--knob=boss_shrine=0 --mods=foes,heroes,bridge,chests,devmenu --zone=map146 --demotest=tail --hero
demoactivepause||--mods=foes,heroes,bridge,chests,devmenu --zone=map148 --demotest=activepause --hero
demobosstome||--knob=boss_shrine=0 --mods=foes,heroes,bridge,chests,devmenu --zone=map146 --demotest=bosstome --hero
demobarsync||--mods=foes,heroes,bridge,chests,devmenu --zone=map146 --look=hero_02 --demotest=barsync --hero
demofoemelee||--mods=foes,heroes,bridge,devmenu --zone=map148 --demotest=foemelee --hero
demomeleereach||--mods=foes,heroes,bridge,devmenu --zone=map148 --look=hero_02 --demotest=meleereach --hero
demogateline||--knob=boss_shrine=0 --mods=foes,heroes,bridge,devmenu --zone=map146 --demotest=gateline --hero
demowipe||--mods=foes,heroes,bridge --zone=map146 --look=hero_02 --timescale=4 --demotest=wipe --hero
demodp||--mods=foes,heroes,bridge --zone=map146 --look=hero_02 --demotest=dp --hero
demospent||--mods=foes,heroes,bridge --zone=map146 --look=hero_02 --timescale=4 --demotest=spent --hero
demospentwipe||--mods=foes,heroes,bridge --zone=map146 --look=hero_02 --timescale=4 --demotest=spentwipe --hero
demodeathcount||--mods=foes,heroes,bridge,devmenu --zone=map148 --demotest=deathcount --hero
demoadrenaline||--mods=foes,heroes,bridge --zone=map146 --look=hero_02 --demotest=adrenaline --hero
portalblock||--knob=boss_shrine=0 --mods=foes,heroes,bridge --zone=map146 --demotest=portalblock --hero
demochests162||--mods=foes,heroes,bridge,chests --zone=map162 --spawn=-14900,16900 --demotest=chests --hero
demohunt||--knob=boss_shrine=0 --mods=foes,heroes,bridge,waves --zone=map146 --look=hero_02 --timescale=4 --demotest=hunt --hero
demohuntspawn||--mods=foes,heroes,bridge,waves --zone=map146 --knob=wave_live_cap_p2=60 --look=hero_02 --timescale=4 --testtimeout=1200 --demotest=huntspawn --hero
demohuntsched||--mods=foes,heroes,bridge,waves --zone=map146 --knob=wave_live_cap_p2=60 --look=hero_02 --timescale=4 --testtimeout=1200 --demotest=huntsched --hero
demohuntcap||--mods=foes,heroes,bridge,waves --zone=map146 --look=hero_02 --timescale=4 --testtimeout=1200 --demotest=huntcap --hero
demohuntstill||--mods=foes,heroes,bridge,waves --zone=map146 --look=hero_02 --timescale=4 --testtimeout=1200 --knob=wave_live_cap_p2=60 --demotest=huntstill --hero
demohuntchase||--knob=foe_opening=0 --mods=foes,heroes,bridge,waves --zone=map146 --look=hero_02 --timescale=4 --testtimeout=1200 --demotest=huntchase --hero
demohuntboss||--mods=foes,heroes,bridge,waves,chests --zone=map146 --look=hero_02 --timescale=4 --testtimeout=1200 --knob=wave_live_cap_p2=60,boss_shrine=0 --demotest=huntboss --hero
demohuntguards||--mods=foes,heroes,bridge,waves,chests --zone=map146 --look=hero_02 --timescale=4 --knob=wave_guards=1 --demotest=huntguards --hero
demoxpmult||--mods=foes,heroes,bridge,waves,chests --zone=map146 --look=hero_02 --demotest=xpmult --hero
demohuntmeter||--knob=foe_opening=0,boss_shrine=0 --mods=foes,heroes,bridge,waves --zone=map146 --look=hero_02 --testtimeout=1500 --demotest=huntmeter_still --hero
demohuntmeterwalk||--knob=foe_opening=0,boss_shrine=0 --mods=foes,heroes,bridge,waves --zone=map146 --look=hero_02 --testtimeout=1500 --demotest=huntmeter_walk --hero
demohuntfront||--mods=foes,heroes,bridge,waves --zone=map146 --look=hero_02 --timescale=4 --demotest=huntfront --hero
demostage147||--knob=boss_shrine=0 --mods=foes,heroes,bridge,waves --zone=map147 --seed=26210 --demotest=stageup --hero
demobosszone||--knob=boss_shrine=0 --mods=foes,heroes,bridge,waves --zone=map145 --seed=26210 --demotest=bosszone --hero
demobosszonereset||--knob=boss_shrine=0,again_keeps=0 --mods=foes,heroes,bridge,waves --zone=map145 --seed=26210 --demotest=bosszone --hero
demowarp||--mods=foes,heroes,bridge,waves,chests --zone=map146 --demotest=warp --hero
demowarp145||--mods=foes,heroes,bridge,waves,chests --zone=map145 --demotest=warp --hero
demonames||--mods=foes,heroes,bridge,chests --zone=map146 --demotest=names --hero
demowaves161||--knob=boss_shrine=0 --mods=foes,heroes,bridge,waves --zone=map161 --spawn=12000,23200 --timescale=4 --testtimeout=600 --demotest=waves --hero
demofrostchasm||--knob=frost_hazards=1 --mods=foes,heroes,bridge,knobs --zone=map161 --demotest=frost_chasm --hero
demoviewfirst||--mods=foes,heroes,bridge,waves --zone=map162 --spawn=-14900,16900 --demotest=viewfirst --hero
demoviewfirst161||--mods=foes,heroes,bridge,waves --zone=map161 --spawn=12000,23200 --demotest=viewfirst --hero
demotargetdown||--mods=foes,heroes,bridge,waves --zone=map146 --knob=wave_hunt=0 --seed=26210 --demotest=targetdown --hero
demonoleash||--mods=foes,heroes,bridge,waves --zone=map146 --knob=wave_hunt=0 --seed=26210 --demotest=noleash --hero
demolivelink||--mods=foes,heroes,bridge,waves --zone=map146 --knob=wave_hunt=0 --seed=26210 --demotest=livelink --hero
demoheroaitable||--mods=foes,heroes,bridge --zone=map146 --demotest=heroaitable --hero
demoheroailoop||--mods=foes,heroes,bridge --zone=map146 --demotest=heroailoop --hero
demofoerhythm||--knob=boss_shrine=0 --mods=foes,heroes,bridge,waves --zone=map146 --seed=26210 --demotest=foerhythm --hero
demokilltime||--knob=foe_opening=0,wave_hunt=0 --mods=foes,heroes,bridge,waves --zone=map146 --seed=26210 --demotest=killtime --look=hero_02 --hero
demoallyres||--mods=foes,heroes,bridge,waves --zone=map146 --seed=26210 --demotest=allyres --look=hero_02 --hero
demorehop||--mods=foes,heroes,bridge --zone=map146 --demotest=rehop --hero
demofoesafter||--knob=boss_shrine=0 --mods=foes,heroes,bridge --zone=map146 --demotest=foesafter --hero
demopartyhop||--mods=foes,heroes,bridge,waves --zone=map148 --timescale=4 --demotest=partyhop --hero
demoalonehop||--mods=foes,heroes,bridge,waves --zone=map148 --timescale=4 --demotest=alonehop
demobaredit||--mods=heroes,bridge --zone=map148 --timescale=4 --demotest=baredit --hero
demoherobarhold||--knob=boss_shrine=0 --mods=foes,heroes,bridge,waves --zone=map148 --timescale=4 --demotest=herobarhold --hero
demozone||--knob=boss_shrine=0 --mods=foes,heroes,bridge,waves --zone=map146 --timescale=4 --demotest=zone --hero
demodrive||--mods=foes,heroes,bridge --zone=map146 --demotest=drive --drive --hero
demodrivedeath||--mods=foes,heroes,bridge --zone=map146 --demotest=drivedeath --drive --hero
demodrive2||--mods=foes,heroes,bridge --zone=map146 --demotest=drive2 --hero
demodrivehud||--mods=foes,heroes,bridge --zone=map146 --demotest=drivehud --hero
demodriveclick||--mods=foes,heroes,bridge --zone=map146 --demotest=driveclick --hero
demoheroattrs||--mods=foes,heroes,bridge --zone=map146 --demotest=heroattrs --hero
demodrivecast||--mods=foes,heroes,bridge --zone=map146 --demotest=drivecast --hero
demodrivehandback||--mods=foes,heroes,bridge --zone=map146 --demotest=drivehandback --hero
demodriveportal||--knob=boss_shrine=0 --mods=foes,heroes,bridge --zone=map146 --demotest=driveportal --hero
demodriveai||--mods=foes,heroes,bridge --zone=map146 --demotest=driveai --hero
demodrive3||--mods=foes,heroes,bridge --zone=map146 --demotest=drive3 --hero
demoknobcmd||--mods=foes,heroes,bridge --zone=map146 --demotest=knobcmd --hero
demoliveknobs||--mods=foes,heroes,bridge --zone=map146 --demotest=liveknobs --hero
demoinstance||--mods=foes,heroes,bridge --zone=map146 --demotest=instance --hero
democity||--knob=boss_shrine=0 --mods=foes,heroes,bridge,waves,chests --zone=map148 --seed=7 --timescale=4 --demotest=citystart --hero
democity146||--knob=boss_shrine=0 --mods=foes,heroes,bridge,waves,chests --zone=map146 --seed=7 --timescale=4 --demotest=citystart --hero
demolook||--knob=boss_shrine=0 --mods=foes,heroes,bridge --zone=map146 --demotest=look --look=hero_02 --hero
demolookno||--knob=boss_shrine=0 --mods=foes,heroes,bridge --zone=map146 --demotest=lookno --hero
demolookwait||--mods=foes,heroes,bridge --zone=map146 --demotest=lookwait --look=hero_02 --hero
democharpick1||--mods=foes,heroes,bridge,chests --zone=map148 --demotest=charpick --charpick=1 --hero
democharpick2||--mods=foes,heroes,bridge,chests --zone=map148 --demotest=charpick --charpick=2 --hero
democharpick3||--mods=foes,heroes,bridge,chests --zone=map148 --demotest=charpick --charpick=3 --hero
democharpick4||--mods=foes,heroes,bridge,chests --zone=map148 --demotest=charpick --charpick=4 --hero
democharpick5||--mods=foes,heroes,bridge,chests --zone=map148 --demotest=charpick --charpick=5 --hero
democharpick6||--mods=foes,heroes,bridge,chests --zone=map148 --demotest=charpick --charpick=6 --hero
democharpicklook||--mods=foes,heroes,bridge,chests --zone=map148 --demotest=charpick --charpick=1 --look=hero_03 --hero
democityheroes||--mods=foes,heroes,bridge,chests --zone=map148 --demotest=cityheroes
democityheroeslook||--mods=foes,heroes,bridge,chests --zone=map148 --demotest=cityheroes --look=hero_47
democityheroes90||--mods=foes,heroes,bridge,chests --zone=map148 --demotest=cityheroes --charpick=5
demoenchend||--mods=foes,heroes,bridge --zone=map146 --demotest=enchend --hero
demowarelites||--mods=foes,heroes,bridge --zone=map146 --look=hero_02 --demotest=warelites --hero
democastpkt||--mods=foes,heroes,bridge --zone=map146 --demotest=castpkt --look=hero_03 --hero
demolookspell||--mods=foes,heroes,bridge --zone=map146 --demotest=lookspell --look=hero_03 --hero
demolookbody||--mods=foes,heroes,bridge --zone=map146 --demotest=lookbody --look=hero_02 --hero
demolookbody5||--mods=foes,heroes,bridge --zone=map146 --demotest=lookbody5 --look=hero_03 --hero
demotomegate||--mods=foes,heroes,bridge --zone=map146 --timescale=4 --demotest=tomegate --look=hero_02 --hero
demolookbad||--knob=boss_shrine=0 --mods=foes,heroes,bridge --zone=map146 --demotest=lookbad --look=hero_99 --hero
coop2||--mods=foes,heroes,bridge --zone=map146 --demotest=coop2 --hero
demomarks||--mods=foes,heroes,bridge,chests --zone=map146 --demotest=marks --hero
quest1||--mods=foes,heroes,bridge,chests --zone=map146 --demotest=quest1 --hero
quest2||--mods=foes,heroes,bridge,chests --zone=map146 --demotest=quest2 --hero
tomes||--mods=foes,heroes,bridge,chests --zone=map146 --demotest=tomes --look=hero_02 --hero
projectiles_test||
spool||
skill_derive||
quitlint||
namecheck||
namecheck_test||
fmt_check||
fallback_test||
ag5test||--zone=map146 --mods=heroes --ag5test
ar4test||--zone=map146 --mods=devmenu --ar4test
ar6test||--zone=map146 --ar6test
as1test||--zone=map146 --as1test
as2test||--zone=map146 --as2test
as3test||--zone=map146 --as3test
bltest||--zone=map146 --bltest
as4test||--zone=map146 --as4test
attackinterrupttest||--zone=map146 --attackinterrupttest
attackskiptest||--zone=map146 --attackskiptest
batterytest||--zone=map146 --mods=heroes --batterytest
bs1test||--zone=map146 --bs1test
bundletest||--mods=foes --explore=160 --bundletest
calltest||--zone=map146 --spawn=8674,-4700 --calltest --mods=heroes
cap2test||--zone=map146 --cap2test
cf1test||--zone=map146 --cf1test
corpsetest||--zone=map146 --spawn=8674,-4700 --mods=heroes --corpsetest
costmodtest||--mods=foes --explore=160 --costmodtest
de3test||--mods=foes --explore=160 --de3test
dealtest||--mods=foes --explore=160 --dealtest
dervishlosstest||--mods=foes --explore=160 --dervishlosstest
descruletest||--zone=map146 --descruletest
desctest||--zone=map146 --desctest
dh1test||--zone=map146 --mods=heroes --dh1test
dm1test||--zone=map146 --dm1test
dm2test||--zone=map146 --mods=presearing --dm2test
dm6test||--zone=map146 --mods=devmenu --dm6test
dmgtypetest||--zone=map146 --dmgtypetest
dr3test||--zone=map146 --dr3test
dr4test||--zone=map146 --dr4test
dr5test||--zone=map146 --dr5test
dr8test||--zone=map146 --dr8test
durationtest||--zone=map146 --durationtest
el1test||--zone=map146 --el1test
el2test||--zone=map146 --el2test
elitetest||--zone=map146 --elitetest
em1btest||--zone=map146 --em1btest
em1ctest||--zone=map146 --em1ctest
em1d2test||--zone=map146 --em1d2test
em1d3test||--zone=map146 --em1d3test
em1dtest||--zone=map146 --em1dtest
em1rpdtest||--zone=map146 --mods=foes --em1rpdtest
em1test||--zone=map146 --em1test
em2btest||--zone=map146 --em2btest
em2ctest||--zone=map146 --mods=heroes --em2ctest
em2dtest||--zone=map146 --em2dtest
em2etest||--zone=map146 --em2etest
em2ftest||--zone=map146 --em2ftest
em2test||--zone=map146 --mods=heroes --em2test
emote4test||--zone=map146 --emote4test
energycaptest||--zone=map146 --energycaptest
fa1test||--zone=map146 --fa1test
foeskilltest||--zone=map146 --foeskilltest
formtest||--zone=map146 --formtest
gametimetest||--zone=map146 --gametimetest
gp1btest||--zone=map146 --gp1btest
gp1test||--zone=map146 --gp1test
gp2btest||--zone=map146 --mods=heroes --gp2btest
gp2test||--zone=map146 --gp2test
gp3test||--zone=map146 --gp3test
gp5test||--zone=map146 --mods=heroes --gp5test
grasptest||--mods=foes --explore=160 --grasptest
halfwayhittest||--zone=map146 --halfwayhittest
herooffhandtest||--zone=map146 --herooffhandtest
hx1test||--zone=map146 --hx1test
hx2atest||--zone=map146 --hx2atest
hx2btest||--zone=map146 --hx2btest
hx2cgtest||--zone=map146 --hx2cgtest
hx2ctest||--mods=foes --explore=160 --hx2ctest
ik1test||--zone=map146 --ik1test
immunitytest||--zone=map146 --immunitytest
kd6test||--zone=map146 --kd6test
kdspirittest||--mods=foes --explore=160 --kdspirittest
kt1test||--zone=map146 --kt1test
lo1test||--zone=map146 --lo1test
lo2test||--zone=map146 --lo2test
me2test||--zone=map146 --me2test
minionxptest||--zone=map146 --minionxptest
misshooktest||--zone=map146 --misshooktest
mk2test||--zone=map146 --mk2test
monktest||--zone=map146 --monktest
ms3test||--zone=map146 --ms3test
navmeshtest||--zone=map146 --navmeshtest
navpathtest||--zone=map146 --navpathtest
arrivaltest||--zone=map146 --arrivaltest
ne1test||--zone=map146 --ne1test
ne2test||--zone=map146 --ne2test
nowritetest||--zone=map146 --nowritetest
nr1test||--zone=map146 --nr1test
nr3test||--zone=map146 --nr3test
onetest||--zone=map146 --onetest
pa9test||--zone=map146 --mods=heroes --pa9test
partyaitest||--zone=map146 --mods=heroes --partyaitest
partywidetest||--zone=map146 --partywidetest
pc1test||--zone=map146 --pc1test
pertest||--mods=foes --explore=160 --pertest
pickuptest||--zone=map146 --pickuptest
ra2test||--zone=map146 --ra2test
ra3test||--zone=map146 --ra3test
rd1test||--zone=map146 --rd1test
reapplytest||--zone=map146 --reapplytest
rechargecaptest||--zone=map146 --rechargecaptest
red4test||--zone=map146 --red4test
reductionfromtest||--mods=foes --explore=160 --reductionfromtest
reductiontest||--zone=map146 --reductiontest
requirementtest||--zone=map146 --requirementtest
rf1test||--zone=map146 --rf1test
rg1test||--zone=map146 --rg1test
rt1test||--zone=map146 --rt1test
rt2test||--zone=map146 --rt2test
runetest||--zone=map146 --runetest
rv12btest||--zone=map146 --rv12btest
ry1test||--zone=map146 --ry1test
savecompattest||--zone=map148 --savecompattest
sc6test||--zone=map146 --sc6test
sc8test||--zone=map146 --sc8test
sec1test||--zone=map146 --secondary=1 --sec1test
sec2test||--zone=map146 --secondary=1 --sec2test
sec3test||--zone=map148 --mods=heroes --sec3test
selecttest||--zone=map146 --spawn=8674,-4700 --selecttest --mods=heroes --save
selftriggertest||--zone=map146 --selftriggertest
sh2test||--zone=map146 --sh2test
skillcalltest||--zone=map146 --skillcalltest
skillfieldstest||--zone=map146 --skillfieldstest
spirithittest||--zone=map146 --spirithittest
keptcodetest||--zone=map146 --spawn=8674,-4700 --keptcodetest --mods=heroes
stealtest||--mods=foes --explore=160 --stealtest
struckattacktest||--zone=map146 --struckattacktest
t6test||--zone=map146 --t6test
taintedtest||--mods=foes --explore=160 --taintedtest
tg4btest||--zone=map146 --tg4btest
tg4dtest||--zone=map146 --tg4dtest
tg4test||--zone=map146 --tg4test
tg6test||--zone=map146 --tg6test
tm1test||--zone=map148 --tm1test
tm2test||--zone=map148 --tm2test
tm4test||--zone=map148 --tm4test
tp1test||--zone=map146 --tp1test
traptest||--zone=map146 --traptest
tx1test||--zone=map146 --tx1test
unblocktest||--zone=map146 --unblocktest
upgradeitemtest||--zone=map146 --mods=devmenu --upgradeitemtest
upkeeptest||--zone=map146 --upkeeptest
wellaitest||--zone=map146 --spawn=8674,-4700 --mods=heroes --wellaitest
profanewelltest||--zone=map146 --profanewelltest
wp9test||--zone=map146 --wp9test
wx1test||--zone=map146 --wx1test
wx2test||--zone=map146 --wx2test
wx3test||--zone=map146 --wx3test
xp6test||--zone=map146 --xp6test"
COMMON="--gamedir=${OPENGW_DATA:-./data}/gwsrc --yes --cache=$cache --seed=7 --mods=presearing,presearing_quests,presearing_traders,foes,mounts,devmenu"
row() {  # row <name> <key> <args>: one test; its results line goes to $out/<name>.$p.res
	local name=$1 key=$2 args=$3 log=$out/$1.$p.log xdg="" eng="--fixed-fps 60" game rc=0 t0 sum d secs to nfail
	[ -n "$key" ] && xdg=${prof[$key]}
	game="$COMMON $args"
	case " $args " in *" --save "*|*" --save="*) ;; *) game="$game --nosave" ;; esac
	[ "$name" = rulesdump ] && { eng="--script res://tests/rules_dump.gd"; game="--cache=$cache --check"; }
	[ "$name" = manifest_test ] && { eng="--script res://tests/manifest_test.gd"; game=""; }
	[ "$name" = fallback_test ] && { eng="--script res://tests/fallback_test.gd"; game=""; }
	[ "$name" = alforged_test ] && { eng="--script res://tests/alforged_test.gd"; game=""; }
	[ "$name" = knobs_test ] && { eng="--script res://tests/knobs_test.gd"; game=""; }
	[ "$name" = quest_test ] && { eng="--script res://tests/quest_test.gd"; game=""; }
	[ "$name" = cachelock_test ] && { eng="--script res://tests/cachelock_test.gd"; game=""; }
	[ "$name" = cachelock_bad_test ] && { eng="--script res://tests/cachelock_bad_test.gd"; game=""; }
	[ "$name" = upgrades_test ] && { eng="--script res://tests/upgrades_test.gd"; game=""; }
	[ "$name" = item_effects_test ] && { eng="--script res://tests/item_effects_test.gd"; game=""; }
	[ "$name" = conditions_test ] && { eng="--script res://tests/conditions_test.gd"; game=""; }
	[ "$name" = players_test ] && { eng="--script res://tests/players_test.gd"; game=""; }
	[ "$name" = tables_test ] && { eng="--script res://tests/tables_test.gd"; game="--cache=$cache"; }
	[ "$name" = projectiles_test ] && { eng="--script res://tests/projectiles_test.gd"; game=""; }
	[ "$name" = skill_derive ] && { eng="--script res://tests/skill_derive.gd"; game="--cache=$cache --ids=18,95,121,183,543,571,1299,1352 --check"; }  # S11a: fixed ids, every emitted row valid
	[ "$name" = spool ] && { eng="--script res://tests/spool_test.gd"; game=""; }
	t0=$(date +%s)
	if [ "$name" = namecheck ]; then  # no engine: no name from the user's text in tracked files (tools/namecheck.py)
		python3 -I "$wt/opengw/tools/namecheck.py" "$wt" "$cache" > "$log" 2>&1 || rc=$?
		[ "$rc" -eq 0 ] || echo "FAIL namecheck rc $rc" >> "$log"
	elif [ "$name" = namecheck_test ]; then  # no engine: namecheck fails closed (tools/namecheck_test.sh)
		bash "$wt/opengw/tools/namecheck_test.sh" "$wt" "$cache" > "$log" 2>&1 || rc=$?
		[ "$rc" -eq 0 ] || echo "FAIL namecheck_test rc $rc" >> "$log"
	elif [ "$name" = fmt_check ]; then  # no engine: wire.gd's FMT against OpenTyria's msgdefs.c, and its own rows (tools/wire)
		python3 -I "$wt/opengw/tools/wire/fmt_check_test.py" > "$log" 2>&1 || rc=$?
		python3 -I "$wt/opengw/tools/valueids/valueids_test.py" >> "$log" 2>&1 || rc=$?  # the 0x9F-0xA3 value-id table (tools/valueids)
		[ "$rc" -eq 0 ] || echo "FAIL fmt_check rc $rc" >> "$log"
	elif [ "$name" = quitlint ]; then  # no engine: every test block in test.gd ends the run
		python3 -I "$wt/opengw/tools/quitlint.py" "$wt/opengw/godot/tests/test.gd" > "$log" 2>&1 || rc=$?
		grep -q . "$log" || echo "quitlint: no output" >> "$log"
		[ "$rc" -eq 0 ] || echo "FAIL quitlint rc $rc" >> "$log"
	elif [ -z "$xdg" ]; then
		sum=$("$GRUN" "$wt" "$log" $eng -- --testtimeout=300 $game) || true  # grun exits 0; the engine's rc is in its rc= line
		rc=$(echo "$sum" | sed -n 's/^rc=\([0-9]*\) .*/\1/p'); rc=${rc:-1}
	else
		d=$(mktemp -d "$out/home.XXXX")
		env HOME="$d" XDG_DATA_HOME="$xdg" XDG_CONFIG_HOME="$d/.config" timeout "${GRUN_TIMEOUT:-900}" "$G" --headless --audio-driver Dummy \
			--path "$wt/opengw/godot" $eng -- --testtimeout=300 $game > "$log" 2>&1 || rc=$?
	fi
	secs=$(( $(date +%s) - t0 ))
	to=$(grep -q 'still running after' "$log" && echo yes || echo no)
	nfail=$(grep -c 'FAIL' "$log" || true)
	[ "$name" = cachelock_test -o "$name" = cachelock_bad_test ] && nfail=$((nfail + $(grep -c 'SCRIPT ERROR' "$log" || true)))  # a script error in a worker is the race itself
	if [ "$name" = rulesdump ]; then  # the census rows must all say differ 0, and there must be some
		nfail=$(grep 'census' "$log" | grep -vc 'differ 0$' || true)
		[ "$(grep -c 'census' "$log" || true)" -gt 0 ] || nfail=$((nfail + 1))
	fi
	nerr=$(grep -c 'SCRIPT ERROR' "$log" || true)
	printf '%-15s pass %d rc %3d err %d fail %d timeout %s %ds%s\n' "$name" "$p" "$rc" "$nerr" \
		"$nfail" "$to" "$secs" "$([ "$rc" -eq 0 ] && [ "$nerr" -eq 0 ] && [ "$nfail" -eq 0 ] && [ "$to" = no ] || echo ' FAIL')" > "$out/$name.$p.res"  # a non-zero engine rc (a crash: 134), any SCRIPT ERROR, any FAIL line (a demo test exits 0 after its asserts fail) or a timeout fails the row (the cachelock rows count the errors as the race too, above)
}
unknown=()  # a name that is no row would run nothing and exit 0: a typo must not read green
for n in $only; do [[ "$SUITE" == "$n|"* || "$SUITE" == *$'\n'"$n|"* ]] || unknown+=("$n"); done
[ "${#unknown[@]}" -eq 0 ] || { echo "leansuite: unknown row name: ${unknown[*]}" >&2; exit 2; }
T0=$(date +%s)
bad=0  # rows of this run marked FAIL: a non-zero engine rc, a SCRIPT ERROR, a FAIL line, a timeout, or no result (tools/leansuite_failcheck.sh checks it)
for p in $(seq 1 "$passes"); do
	declare -A prof=() seen=()
	names=()
	rm -f "$out"/*."$p".res  # a row that dies leaves no result, never an old one
	first=1
	while IFS='|' read -r name key args; do
		[ "$only" != "  " ] && [[ "$only" != *" $name "* ]] && continue
		names+=("$name")
		[ -n "$key" ] && [ -z "${prof[$key]:-}" ] && prof[$key]=$(mktemp -d "$out/xdg-$key.XXXX")
	done <<< "$SUITE"
	while IFS='|' read -r name key args; do
		[[ " ${names[*]} " != *" $name "* ]] && continue
		[ -n "$key" ] && [ -n "${seen[$key]:-}" ] && continue  # its group already runs
		while [ "$(jobs -rp | wc -l)" -ge "$j" ]; do wait -n || true; done
		if [ -z "$key" ]; then
			row "$name" "$key" "$args" &
		else  # the runs of one key share a user dir: in suite order, one after another
			seen[$key]=1
			( while IFS='|' read -r n2 k2 a2; do [ "$k2" = "$key" ] && [[ " ${names[*]} " == *" $n2 "* ]] && row "$n2" "$k2" "$a2"; done <<< "$SUITE" ) &
		fi
		[ "$first" = 1 ] && { wait; first=0; }  # the first row runs alone: a stale cache converts once, not in six rows at once
	done <<< "$SUITE"
	wait
	for name in "${names[@]}"; do
		f="$out/$name.$p.res"
		[ -s "$f" ] || printf '%-15s pass %d NO RESULT (the row died) FAIL\n' "$name" "$p" > "$f"
		tee -a "$out/results.txt" < "$f"
		! grep -q ' FAIL$' "$f" || bad=$((bad + 1))
	done
	unset prof seen
done
echo "leansuite: $(( $(date +%s) - T0 ))s wall, -j $j$([ "$bad" -eq 0 ] || echo ", $bad ROW(S) FAILED")"
[ "$bad" -eq 0 ]
