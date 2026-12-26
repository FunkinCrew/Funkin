package funkin.ui.debug.asseteditor.components;

#if FEATURE_ASSET_EDITOR
import haxe.ui.containers.Box;
import haxe.ui.containers.dialogs.Dialog;
import haxe.ui.containers.dialogs.Dialog.DialogButton;
import haxe.ui.containers.dialogs.Dialog.DialogEvent;
import haxe.ui.util.Color;

/**
 * A color wheel dialog.
 */
@:build(haxe.ui.ComponentBuilder.build('assets/exclude/ui/editors/chart-editor/dialogs/color-picker.xml'))
class AssetEditorColorPicker extends Dialog
{
  /**
   * Called with the color when Apply is pressed.
   */
  public var onColorSelected:Null<Color->Void> = null;

  /**
   * @param startColor The color the wheel starts on.
   * @param palette Up to 8 colors shown below the wheel.
   */
  public function new(startColor:Color, ?palette:Array<Color>)
  {
    super();
    this.closable = true;

    var colors:Array<Color> = palette ?? [];
    var boxes:Array<Box> = [
      colorPalette1, colorPalette2, colorPalette3, colorPalette4, colorPalette5, colorPalette6, colorPalette7, colorPalette8
    ];
    for (i => box in boxes)
    {
      box.hidden = i >= colors.length;
      if (i < colors.length) box.backgroundColor = colors[i];
      box.onClick = _ -> colorPicker.currentColor = box.backgroundColor;
    }
    colorPicker.currentColor = startColor;
    var fixedStart:Bool = false;
    colorPicker.onChange = function(_)
    {
      if (fixedStart || colorPicker.currentColor != 0x000000) return;
      fixedStart = true;
      new flixel.util.FlxTimer().start(0.05, _ -> colorPicker.currentColor = startColor);
    };

    buttonCancel.onClick = _ -> hideDialog(DialogButton.CANCEL);
    buttonApply.onClick = _ -> hideDialog(DialogButton.APPLY);
    onDialogClosed = function(event:DialogEvent)
    {
      if (event.button == DialogButton.APPLY && onColorSelected != null) onColorSelected(colorPicker.currentColor);
    };
  }

  public static function build(startColor:Color, onColorSelected:Color->Void, ?palette:Array<Color>):AssetEditorColorPicker
  {
    var dialog:AssetEditorColorPicker = new AssetEditorColorPicker(startColor, palette);
    dialog.onColorSelected = onColorSelected;
    dialog.showDialog(true);
    return dialog;
  }
}
#end
