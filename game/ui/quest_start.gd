class_name UiQuestStart
extends UiSheet
## Before the solo adventure: what it is, how hard, and going on with a saved run or starting a new one.

const HARD := ["5 hearts, and enemies that miss a lot.", "3 hearts.", "3 hearts, and enemies that are tougher and smarter."]

var _levels: Array[Button] = []
var _about: Label
var _note: Label
var _trouble: UiTrouble
var _medals: HFlowContainer  # the classes, and which of them have made it to the end
var _go_on: Button
var _new: Button


func _ready() -> void:
	build("Solo adventure")
	body.custom_minimum_size.x = 700
	body.add_theme_constant_override("separation", 16)
	body.add_child(UiLook.wrapped(UiLook.label("Five chapters, five bosses, and only you. Choose your way on the map, and pick an upgrade after every fight. Losing a fight costs a heart. Lose them all and the run is over.", 20, UiLook.ON_PANEL), 700))
	var row := HBoxContainer.new()
	body.add_child(row)
	var l := UiLook.label("How hard", 20, UiLook.ON_PANEL, UiLook.HEAVY)
	l.custom_minimum_size.x = 120
	row.add_child(l)
	for i in Sim.SKILLS.size():
		var b := UiLook.button(ui, Sim.SKILLS[i].name, func(): ui.options.set_bots(i), "", false)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		_levels.append(b)
		row.add_child(b)
	_about = UiLook.label("", UiLook.TEXT, UiLook.ON_PANEL, UiLook.HEAVY)
	body.add_child(_about)
	_trouble = UiTrouble.new(ui, UiLook.ON_PANEL, false)
	body.add_child(_trouble)
	_medals = HFlowContainer.new()
	_medals.add_theme_constant_override("h_separation", 6)
	_medals.add_theme_constant_override("v_separation", 4)
	body.add_child(_medals)
	_note = UiLook.label("", UiLook.SMALL, UiLook.ON_PANEL)
	body.add_child(_note)
	foot.alignment = BoxContainer.ALIGNMENT_END
	_new = UiLook.button(ui, "New run", _begin.bind(true), "", false)
	foot.add_child(_new)
	_go_on = UiLook.button(ui, "", _begin.bind(false), "MainButton", false)
	foot.add_child(_go_on)
	ui.options.changed.connect(refresh)
	refresh()


func open() -> void:
	refresh()
	super()


func refresh() -> void:
	var run := ui.quest_saved
	pick_one(_levels, ui.options.bots)
	_trouble.refresh()
	_show_medals()
	_about.text = HARD[ui.options.bots]
	_new.theme_type_variation = "MainButton" if run.is_empty() else ""
	_new.text = "Start" if run.is_empty() else "New run"
	_go_on.visible = not run.is_empty()
	_go_on.text = "Continue, chapter %d" % (run.get("chapter", 0) + 1)
	_note.text = "How hard it is counts for a new run, which replaces the one you can continue." if run else "You can stop at any time and go on later."


func _show_medals() -> void:
	UiLook.clear(_medals)
	_medals.visible = ui.record.count("quest_won") > 0
	_medals.add_child(UiLook.label("Finished as", 20, UiLook.ON_PANEL, UiLook.HEAVY))
	for i in Cards.LIST.size():
		if Cards.LIST[i].has("becomes"):
			var done: bool = ui.record.sets.quest_classes.has(i)
			var t := UiLook.tag(Cards.LIST[i].name if done else Cards.LIST[i].name + "?", UiLook.HOT if done else UiLook.PAPER_LOW, 16)
			t.modulate.a = 1.0 if done else 0.6
			_medals.add_child(t)


func _begin(fresh: bool) -> void:
	close()
	ui.quest_pressed.emit(ui.menu._named(), fresh)
