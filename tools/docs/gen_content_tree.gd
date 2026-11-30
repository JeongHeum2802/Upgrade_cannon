extends Node
## 콘텐츠 계층 문서 생성기: 게임 데이터(대포, 카드, 작업장 연구)를 읽어 docs/content_tree.md 를 다시 씁니다.
## 실행: godot --headless --path . res://tools/docs/gen_content_tree.tscn
## 카드·대포·연구를 추가하거나 바꾼 뒤 한 번 실행하면 문서가 데이터와 같아집니다.

const OUT: String = "res://docs/content_tree.md"
const KIND_ORDER: Array[String] = ["module", "skill", "trait"]

var lines: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_build()
	var f: FileAccess = FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	print("wrote ", ProjectSettings.globalize_path(OUT))
	get_tree().quit()


func w(s: String = "") -> void:
	lines.append(s)


func _one_line(s: String) -> String:
	return s.replace("\n", " ")


func _list(a: Variant) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for x in a:
		parts.append("`%s`" % str(x))
	return ", ".join(parts) if not parts.is_empty() else "-"


func _research(id: String) -> String:
	if id == "":
		return "처음부터"
	var it: Dictionary = MetaState.item(id)
	if it.is_empty():
		return "`%s` (작업장에 없음!)" % id
	var costs: String = ""
	if it.has("costs"):
		costs = "/".join(PackedStringArray((it["costs"] as Array).map(func(x: Variant) -> String: return str(x))))
	else:
		costs = "%d+%d×단계" % [int(it["cost_base"]), int(it["cost_step"])]
	var gate: String = ""
	if it.has("chassis"):
		gate = ", %s 해금 뒤" % MetaState.item(String(it["chassis"])).get("name", it["chassis"])
	return "연구 `%s` (%s칩%s)" % [id, costs, gate]


func _owner_name(c: Dictionary) -> String:
	var ch: ChassisDef = ChassisDef.find(CardLibrary.owner_of(c))
	return ch.display_name if ch != null else CardLibrary.owner_of(c)


func _how(c: Dictionary) -> String:
	return "대포 해금 시 바로" if String(c.get("requires", "")) == "" else _research(String(c["requires"]))


func _card_row(c: Dictionary) -> String:
	var unlock: String = _research(String(c.get("requires", "")))
	if CardLibrary.owner_of(c) != "" and String(c.get("requires", "")) == "":
		unlock = "대포 해금 시 바로"
	return "| %s | `%s` | %s | %s | %s | %s |" % [c["name"], c["id"], _one_line(String(c.get("desc", ""))), unlock,
		_list(c.get("needs_tags", [])), _list(c.get("tags", []))]


func _card_table(cards: Array, with_bonus: bool = false) -> void:
	if with_bonus:
		w("| 이름 | id | 효과 | %d단계 증폭 | 해금 | 필요 태그 | 태그 |" % CardLibrary.MAX_MODULE_LEVEL)
		w("|---|---|---|---|---|---|---|")
	else:
		w("| 이름 | id | 효과 | 해금 | 필요 태그 | 태그 |")
		w("|---|---|---|---|---|---|")
	for c in cards:
		var row: String = _card_row(c)
		if with_bonus:
			# 효과 칸 뒤에 증폭 칸을 끼워 넣음
			var parts: PackedStringArray = row.split(" | ")
			parts.insert(3, _bonus(c))
			row = " | ".join(parts)
		w(row)


func _bonus(c: Dictionary) -> String:
	var b: String = String(c.get("max_bonus", ""))
	return b if b != "" else "**(미정)**"


func _build() -> void:
	w("# 콘텐츠 계층: 대포 · 진화 · 스킬 · 모듈 · 특성")
	w("")
	w("> 이 문서는 `tools/docs/gen_content_tree.tscn` 이 게임 데이터에서 자동으로 만듭니다. 직접 고치지 말고 데이터를 고친 뒤 다시 생성하세요.")
	w(">")
	w("> `Godot --headless --path . res://tools/docs/gen_content_tree.tscn`")
	w("")
	w("## 규칙")
	w("")
	w("- **대포**는 메인 무기입니다. 무기 성질은 태그로 적습니다 (`hits` 명중 판정, `projectile` 탄환, `beam` 광선, `sustained` 지속, `area` 범위, `pierce` 관통). 진화하면 진화 카드의 태그가 더해집니다.")
	w("- **카드**(모듈·스킬·특성)는 **공용**(`owner` 비어 있음)과 **대포 전용**(`owner` = 대포 id)으로 나뉩니다. 전용 카드는 그 대포로 출격했을 때만 나옵니다.")
	w("- 전용 카드 중 `requires` 가 비어 있는 것은 **대포를 해금하면 바로** 열립니다. 나머지 전용 카드는 작업장 **전용 연구**가 필요하고, 전용 연구는 그 **대포를 해금한 뒤에만** 살 수 있습니다.")
	w("- 카드 뽑기에서 전용 카드는 한 장마다 **%d%%** 확률로 전용 묶음에서 뽑습니다 (`CardLibrary.EXCLUSIVE_SHARE`)." % int(round(CardLibrary.EXCLUSIVE_SHARE * 100.0)))
	w("- **특성과 모듈의 구분**: 특성은 사소한 능력치 변경(공격력·연사·내구도·고철·확률 같은 숫자만 바꿈), 모듈은 게임 안에 눈에 보이는 액티브 효과가 생기는 것(화상, 둔화, 번개, 파편, 폭발처럼 새 사건을 만듦). 새 카드를 만들 때 이 기준으로 종류를 정합니다.")
	var bal: BalanceConfig = load("res://data/balance.tres") as BalanceConfig
	var slot_lv: PackedStringArray = PackedStringArray()
	for l in bal.module_slot_levels:
		slot_lv.append("Lv %d" % l)
	w("- **모듈 칸**: 시작 %d칸, %s 에 1칸씩 늘어나 최대 %d칸. 같은 모듈을 다시 고르면 칸을 더 쓰지 않고 단계가 오릅니다 (최대 %d단계)." % [bal.module_slots_start, ", ".join(slot_lv), bal.module_slots_start + bal.module_slot_levels.size(), CardLibrary.MAX_MODULE_LEVEL])
	w("- `needs_tags` 가 있는 카드는 대포가 그 태그를 모두 가질 때만 나옵니다.")
	w("- **모듈 최대 단계 증폭** (구현됨): 모듈을 %d단계까지 올리면 단계 수치 외에 **증폭 효과**가 하나 더 켜집니다. 카드의 `max_bonus` 에 적고, 아래 표의 \"%d단계 증폭\" 칸에 나옵니다. 공용·전용 모듈 모두 하나씩 가져야 합니다 (없으면 데이터 검사에서 알려줌)." % [CardLibrary.MAX_MODULE_LEVEL, CardLibrary.MAX_MODULE_LEVEL])
	w("- **진화**는 대포마다 정해진 목록(`evolution_ids`)에서 Lv %d 에 고릅니다. 진화도 대포 전용입니다." % (load("res://data/balance.tres") as BalanceConfig).evolution_level)
	w("")

	# --- 대포별 트리
	w("## 대포")
	w("")
	w("| 대포 | id | 해금 | 무기 | 태그 | 진화 수 | 전용 카드 수 |")
	w("|---|---|---|---|---|---|---|")
	var chassis_list: Array[ChassisDef] = ChassisDef.all()
	for ch in chassis_list:
		var unlock: String = "처음부터"
		if ch.unlock_id != "":
			var it: Dictionary = MetaState.item(ch.unlock_id)
			unlock = "로드아웃 %s칩" % str((it.get("costs", ["?"]) as Array)[0])
		var n_ex: int = 0
		for c in CardLibrary.CARDS:
			if CardLibrary.owner_of(c) == ch.id:
				n_ex += 1
		w("| %s | `%s` | %s | `%s` | %s | %d | %d |" % [ch.display_name, ch.id, unlock, ch.weapon_params.get("weapon", "projectile"),
			_list(ch.tags), ch.evolution_ids.size(), n_ex])
	w("")
	for ch in chassis_list:
		w("### %s (`%s`)" % [ch.display_name, ch.id])
		w("")
		w(_one_line(ch.description))
		w("")
		w("- 스탯 배율: 공격력 ×%.2f, 연사 ×%.2f, 사거리 ×%.2f, 내구도 ×%.2f" % [ch.damage_mult, ch.fire_rate_mult, ch.range_mult, ch.hp_mult])
		var si: Dictionary = CardLibrary.SKILL_INFO.get(ch.starting_skill, {})
		w("- **기본 스킬 (Q 칸 자동 장착)**: %s — %s (재사용 %d초)" % [si.get("name", ch.starting_skill), si.get("desc", ""), int(si.get("cooldown", 0))])
		w("- 무기 수치: `%s`" % JSON.stringify(ch.weapon_params))
		w("")
		w("```")
		w("%s" % ch.display_name)
		w("├─ 진화 (Lv %d)" % (load("res://data/balance.tres") as BalanceConfig).evolution_level)
		for i in ch.evolution_ids.size():
			var e: Dictionary = CardLibrary.find(ch.evolution_ids[i])
			var last: bool = i == ch.evolution_ids.size() - 1
			w("│  %s %s — %s%s" % ["└─" if last else "├─", e.get("name", ch.evolution_ids[i]), _one_line(String(e.get("desc", ""))),
				("  [+태그 %s]" % ", ".join(PackedStringArray(e.get("tags", [])))) if e.has("tags") else ""])
		var ex_cards: Array = CardLibrary.CARDS.filter(func(c: Dictionary) -> bool: return CardLibrary.owner_of(c) == ch.id)
		for kind in KIND_ORDER:
			var ks: Array = ex_cards.filter(func(c: Dictionary) -> bool: return c["kind"] == kind)
			w("├─ 전용 %s" % CardLibrary.KIND_NAMES[kind])
			# 전용 스킬에는 그 대포의 기본 스킬(Q 칸 자동 장착)을 맨 위에 적습니다
			if kind == "skill":
				var base_si: Dictionary = CardLibrary.SKILL_INFO.get(ch.starting_skill, {})
				w("│  %s %s — %s  (기본 스킬 · Q 칸 자동 장착, 재사용 %d초)" % ["└─" if ks.is_empty() else "├─",
					base_si.get("name", ch.starting_skill), _one_line(String(base_si.get("desc", ""))), int(base_si.get("cooldown", 0))])
			elif ks.is_empty():
				w("│  └─ (없음)")
			for i in ks.size():
				var c: Dictionary = ks[i]
				var how: String = "대포 해금 시 바로" if String(c.get("requires", "")) == "" else "연구 %s" % c["requires"]
				w("│  %s %s — %s  (%s)" % ["└─" if i == ks.size() - 1 else "├─", c["name"], _one_line(String(c["desc"])), how])
				if kind == "module":
					w("│  %s    └ %d단계 증폭: %s" % [" " if i == ks.size() - 1 else "│", CardLibrary.MAX_MODULE_LEVEL, _bonus(c)])
		var research: Array = MetaState.WORKSHOP.filter(func(it: Dictionary) -> bool: return String(it.get("chassis", "")) == ch.unlock_id and ch.unlock_id != "")
		w("└─ 전용 연구 (작업장)")
		if research.is_empty():
			w("   └─ (없음)")
		for i in research.size():
			var it: Dictionary = research[i]
			w("   %s %s — %s" % ["└─" if i == research.size() - 1 else "├─", it["name"], it["desc"]])
		w("```")
		w("")

	# --- 공용 카드
	w("## 공용 카드")
	w("")
	w("### 기본 스킬 (Q 칸, 대포마다 하나 자동 장착)")
	w("")
	w("| 대포 | 기본 스킬 | 효과 | 재사용 대기 |")
	w("|---|---|---|---|")
	for ch in ChassisDef.all():
		var si: Dictionary = CardLibrary.SKILL_INFO.get(ch.starting_skill, {})
		w("| %s | %s (`%s`) | %s | %d초 |" % [ch.display_name, si.get("name", ch.starting_skill), ch.starting_skill, si.get("desc", ""), int(si.get("cooldown", 0))])
	w("")
	w("아래 공용 스킬 카드는 레벨업 카드로 얻어 W·E 칸을 채웁니다.")
	w("")
	for kind in KIND_ORDER:
		var cs: Array = CardLibrary.CARDS.filter(func(c: Dictionary) -> bool: return c["kind"] == kind and CardLibrary.owner_of(c) == "")
		w("### 공용 %s (%d)" % [CardLibrary.KIND_NAMES[kind], cs.size()])
		w("")
		_card_table(cs, kind == "module")
		w("")

	# --- 전용 카드 전체 표
	# --- 대포 전용: 모듈 / 스킬 / 특성 표를 나눠서
	w("## 대포 전용 모듈")
	w("")
	w("| 대포 | 이름 | id | 효과 | %d단계 증폭 | 해금 | 태그 |" % CardLibrary.MAX_MODULE_LEVEL)
	w("|---|---|---|---|---|---|---|")
	var n_mod: int = 0
	for c in CardLibrary.CARDS:
		if CardLibrary.owner_of(c) == "" or c["kind"] != "module":
			continue
		n_mod += 1
		w("| %s | %s | `%s` | %s | %s | %s | %s |" % [_owner_name(c), c["name"], c["id"], _one_line(String(c["desc"])), _bonus(c), _how(c), _list(c.get("tags", []))])
	if n_mod == 0:
		w("| - | (없음) | | | | | |")
	w("")
	w("## 대포 전용 스킬")
	w("")
	w("기본 스킬(Q 칸 자동 장착)도 그 대포 전용이라 함께 적습니다.")
	w("")
	w("| 대포 | 이름 | id | 효과 | 재사용 대기 | 얻는 법 | 태그 |")
	w("|---|---|---|---|---|---|---|")
	for ch in ChassisDef.all():
		var bs: Dictionary = CardLibrary.SKILL_INFO.get(ch.starting_skill, {})
		w("| %s | %s | `%s` | %s | %d초 | 기본 스킬 · Q 칸 자동 장착 | - |" % [ch.display_name, bs.get("name", ch.starting_skill), ch.starting_skill,
			_one_line(String(bs.get("desc", ""))), int(bs.get("cooldown", 0))])
		for c in CardLibrary.CARDS:
			if CardLibrary.owner_of(c) != ch.id or c["kind"] != "skill":
				continue
			var key: String = String(c["id"]).trim_prefix("skill_")
			var cd: int = int(CardLibrary.SKILL_INFO.get(key, {}).get("cooldown", 0))
			w("| %s | %s | `%s` | %s | %d초 | 레벨업 카드 · %s | %s |" % [ch.display_name, c["name"], c["id"], _one_line(String(c["desc"])), cd, _how(c), _list(c.get("tags", []))])
	w("")
	var ex_traits: Array = CardLibrary.CARDS.filter(func(c: Dictionary) -> bool: return CardLibrary.owner_of(c) != "" and c["kind"] == "trait")
	if not ex_traits.is_empty():
		w("## 대포 전용 특성")
		w("")
		w("| 대포 | 이름 | id | 효과 | 해금 | 태그 |")
		w("|---|---|---|---|---|---|")
		for c in ex_traits:
			w("| %s | %s | `%s` | %s | %s | %s |" % [_owner_name(c), c["name"], c["id"], _one_line(String(c["desc"])), _how(c), _list(c.get("tags", []))])
		w("")

	# --- 스킬 재사용 대기
	w("## 스킬 재사용 대기")
	w("")
	w("| 스킬 | 키 | 재사용 대기 | 기본 스킬인 대포 |")
	w("|---|---|---|---|")
	for k in CardLibrary.SKILL_INFO:
		var owners: PackedStringArray = PackedStringArray()
		for ch in ChassisDef.all():
			if ch.starting_skill == k:
				owners.append(ch.display_name)
		w("| %s | `%s` | %d초 | %s |" % [CardLibrary.SKILL_INFO[k]["name"], k, int(CardLibrary.SKILL_INFO[k]["cooldown"]), ", ".join(owners) if not owners.is_empty() else "-"])
	w("")

	# --- 작업장
	w("## 작업장 연구 전체")
	w("")
	w("| 칸 | 이름 | id | 효과 | 단계 | 비용 | 조건 |")
	w("|---|---|---|---|---|---|---|")
	for it in MetaState.WORKSHOP:
		var costs: String = ""
		if it.has("costs"):
			costs = "/".join(PackedStringArray((it["costs"] as Array).map(func(x: Variant) -> String: return str(x))))
		else:
			costs = "%d + %d×단계" % [int(it["cost_base"]), int(it["cost_step"])]
		var cond: String = "-"
		if it.has("chassis"):
			cond = "%s 해금 뒤" % MetaState.item(String(it["chassis"])).get("name", it["chassis"])
		w("| %s | %s | `%s` | %s | %d | %s | %s |" % [it["branch"], it["name"], it["id"], it["desc"], int(it["max"]), costs, cond])
	w("")

	# --- 검사
	var problems: PackedStringArray = _check()
	w("## 데이터 검사")
	w("")
	if problems.is_empty():
		w("문제 없음.")
	for p in problems:
		w("- ⚠ %s" % p)


## 어긋난 데이터 찾기: 없는 연구, 없는 대포, 진화 목록의 없는 카드
func _check() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var chassis_ids: PackedStringArray = PackedStringArray()
	for ch in ChassisDef.all():
		chassis_ids.append(ch.id)
		for e in ch.evolution_ids:
			if CardLibrary.find(e).is_empty():
				out.append("%s 의 진화 `%s` 카드가 없음" % [ch.id, e])
	for c in CardLibrary.CARDS:
		var req: String = String(c.get("requires", ""))
		if req != "" and MetaState.item(req).is_empty():
			out.append("카드 `%s` 의 연구 `%s` 가 작업장에 없음" % [c["id"], req])
		var o: String = CardLibrary.owner_of(c)
		if o != "" and not chassis_ids.has(o):
			out.append("카드 `%s` 의 대포 `%s` 가 없음" % [c["id"], o])
		if c["kind"] == "module" and String(c.get("max_bonus", "")) == "":
			out.append("모듈 `%s` 의 %d단계 증폭 효과(max_bonus)가 없음" % [c["id"], CardLibrary.MAX_MODULE_LEVEL])
		if c["kind"] == "skill" and not CardLibrary.SKILL_INFO.has(String(c["id"]).trim_prefix("skill_")):
			out.append("스킬 카드 `%s` 의 SKILL_INFO 가 없음" % c["id"])
	for ch in ChassisDef.all():
		var n: int = 0
		for c in CardLibrary.CARDS:
			if CardLibrary.owner_of(c) == ch.id:
				n += 1
		if ch.id != "basic" and n < 3:
			out.append("%s 전용 카드가 %d장뿐 (전용 비율 %d%% 때문에 반복이 잦음, 3장 이상 권장)" % [ch.display_name, n, int(round(CardLibrary.EXCLUSIVE_SHARE * 100.0))])
	return out
