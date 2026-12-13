extends PanelContainer
class_name DialogPanel

@export var dialog_label: TypewriterLabel
## 显示时把面板缩到内容大小（气泡对话用；固定尺寸的面板保持默认 false）
@export var fit_to_content: bool = false

signal finished()
signal dialog_processed(index:int)
signal single_dialog_end(index:int)
## 即将显示的这句对话，转发给立绘节点用来切换表情。
signal dialog_started(dialog: BaseDialog)

func _ready() -> void:
	hide()
	if dialog_label == null:
		push_warning("%s 没有接 dialog_label，这个对话面板用不了。" % name)
		return
	dialog_label.typing_end.connect(_on_dialog_finished)
	dialog_label.dialog_processed.connect(_on_dialog_processed)
	dialog_label.single_dialog_end.connect(_on_single_dialog_end)
	dialog_label.dialog_started.connect(_on_dialog_started)

func show_dialog(dialogs: Array[BaseDialog]):
	if dialog_label == null:
		push_warning("%s 没有接 dialog_label，没法显示对话。" % name)
		return
	dialog_label.show_dialog(dialogs)
	show()
	if fit_to_content:
		_resize_to_content.call_deferred()


## 按文字实际高度收气泡（fit_content 交给容器会算歪，这里自己量）
func _resize_to_content() -> void:
	if dialog_label == null or not visible:
		return
	var height := dialog_label.get_content_height() + 40.0
	size.y = clampf(height, 62.0, 250.0)

func close():
	if dialog_label:
		dialog_label.close()
	hide()

func _on_dialog_finished():
	# 先收起来再发信号：导演可能在这个信号里立刻在这块面板上开下一批对话，
	# 收尾的 hide() 要是排在后面就会把刚开的那段藏掉
	hide()
	finished.emit()

func _on_dialog_processed(index:int):
	dialog_processed.emit(index)
func _on_single_dialog_end(index:int):
	single_dialog_end.emit(index)
func _on_dialog_started(dialog: BaseDialog):
	dialog_started.emit(dialog)
