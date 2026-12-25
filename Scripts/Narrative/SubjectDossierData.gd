extends RefCounted
class_name SubjectDossierData


static func build_entries(gs: Node) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var specs := [
		{
			"cage": 1,
			"code": "LOG 01 // AWAKENING",
			"title": "SECTOR 01 — INITIAL CONTAINMENT",
			"summary": "Subject 006 regained consciousness inside the calibration chamber and bypassed the North Holo-Terminal.",
		},
		{
			"cage": 2,
			"code": "LOG 02 // SENSORY DEPRIVATION",
			"title": "SECTOR 02 — BLACKOUT PROTOCOL",
			"summary": "Facility lights were cut to measure panic navigation and dependence on external guidance.",
		},
		{
			"cage": 3,
			"code": "LOG 03 // INDUSTRIAL DECAY",
			"title": "SECTOR 03 — PHOSPHOR FLOODING",
			"summary": "Timed 5s/2s power cycling in the lower drainage block tested spatial memory under failing infrastructure.",
		},
		{
			"cage": 4,
			"code": "LOG 04 // ADRENALINE STRESS",
			"title": "SECTOR 04 — CRIMSON NIGHTMARE",
			"summary": "Subject survived hostile necrotic specimens and restored the manual breaker grid.",
		},
		{
			"cage": 5,
			"code": "LOG 05 // NEURAL SIMULATION",
			"title": "SECTOR 05 — CORTEX OVERRIDE (DRAGON)",
			"summary": "Neural-hallucinogenic forest simulation: primitive threat projection designed to push cortisol to peak before Lockdown.",
		},
		{
			"cage": 6,
			"code": "LOG 06 // CONTAINMENT BREACH",
			"title": "SECTOR 06 — THE LOCKDOWN",
			"summary": "Subject 006 escaped the observation block during an active breach—only to discover containment approval bore their own file.",
		},
		{
			"cage": 7,
			"code": "LOG 07 // DUPLICATION PARADOX",
			"title": "SECTOR 07 — THE COPY",
			"summary": "Two identical subjects entered the duplication wing. Only one emerged. Original identity remains unverified.",
		},
	]

	for s in specs:
		var c: int = s["cage"]
		var completed: bool = gs.is_cage_completed(c)
		var unlocked: bool = gs.is_cage_unlocked(c)
		var clue_note := _get_clue_note(gs, c)
		entries.append({
			"cage": c,
			"code": s["code"],
			"title": s["title"],
			"unlocked": unlocked,
			"completed": completed,
			"text": s["summary"] if unlocked else "[CLASSIFIED — COMPLETE SECTOR %02d TO DECRYPT]" % maxi(1, c - 1),
			"telemetry": clue_note,
		})
	return entries


static func get_subject_rating(gs: Node) -> String:
	var completed := 0
	var clues_used := 0
	for i in range(1, 8):
		if gs.is_cage_completed(i):
			completed += 1
	if bool(gs.get("cage02_clue_purchased")): clues_used += 1
	if bool(gs.get("cage03_clue_purchased")): clues_used += 1
	if bool(gs.get("cage06_clue_used")): clues_used += 1
	if bool(gs.get("cage07_clue_used")): clues_used += 1

	if completed == 0:
		return "STATUS: OBSERVATION PENDING"
	if clues_used == 0:
		return "EVALUATION: UNCOMPROMISED SUBJECT (%d/7 SECTORS, 0 CLUES)" % completed
	return "EVALUATION: ASSISTED SUBJECT (%d/7 SECTORS, %d CLUES USED)" % [completed, clues_used]


static func _get_clue_note(gs: Node, cage_num: int) -> String:
	match cage_num:
		2: return "ASSISTANCE: CLUE PURCHASED" if bool(gs.get("cage02_clue_purchased")) else "ASSISTANCE: NONE"
		3: return "ASSISTANCE: CLUE PURCHASED" if bool(gs.get("cage03_clue_purchased")) else "ASSISTANCE: NONE"
		5: return "ARMORY: BOW ACQUIRED" if bool(gs.get("cage05_bow_purchased")) else "ARMORY: STANDARD SPEAR"
		6: return "ASSISTANCE: CLUE PENALTY APPLIED" if bool(gs.get("cage06_clue_used")) else "ASSISTANCE: NONE"
		7: return "ASSISTANCE: CLUE PENALTY APPLIED" if bool(gs.get("cage07_clue_used")) else "ASSISTANCE: NONE"
	return "TELEMETRY: RECORDED"
