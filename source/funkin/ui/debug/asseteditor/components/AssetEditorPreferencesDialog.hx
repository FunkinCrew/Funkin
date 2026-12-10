package funkin.ui.debug.asseteditor.components;

#if FEATURE_ASSET_EDITOR
import funkin.save.Save;
import funkin.ui.debug.charting.ChartEditorState.ChartEditorTheme;
import funkin.ui.debug.charting.util.ChartEditorScaleMode;
import haxe.ui.containers.dialogs.Dialog;
import haxe.ui.events.UIEvent;

/**
 * The Asset Editor's preferences, shared with the Chart Editor.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
@:build(haxe.ui.macros.ComponentMacros.build('assets/exclude/ui/editors/asset-editor/dialogs/preferences.xml'))
class AssetEditorPreferencesDialog extends Dialog
{
  var assetEditorState:AssetEditorState;

  /**
   * Off while the controls are filled in.
   */
  var listening:Bool = false;

  public function new(state:AssetEditorState)
  {
    super();
    assetEditorState = state;

    preferencesTheme.selectedIndex = state.theme == ChartEditorTheme.Dark ? 1 : 0;
    preferencesUIScale.pos = Math.round(state.uiScale * 100);
    preferencesThemeMusic.selected = Save.instance.chartEditorThemeMusic.value;
    refreshUIScaleLabel();
    listening = true;
  }

  /**
   * The UI scale label, with a note when the window is too small to show it.
   */
  static function uiScaleText(percent:Int):String
  {
    var maxPercent:Int = Math.floor(ChartEditorScaleMode.windowMaxUIScale() / AssetEditorState.UI_SCALE_FACTOR * 100);
    if (percent > maxPercent) return 'UI scale - $percent% (window fits $maxPercent%)';
    return 'UI scale - $percent%';
  }

  /**
   * Update the UI scale label after the window changes size.
   */
  public function refreshUIScaleLabel():Void
  {
    preferencesUIScaleLabel.text = uiScaleText(Math.round(assetEditorState.uiScale * 100));
  }

  @:bind(preferencesTheme, UIEvent.CHANGE)
  function onChange_preferencesTheme(_):Void
  {
    if (!listening) return;
    assetEditorState.setTheme(preferencesTheme.selectedIndex == 1 ? ChartEditorTheme.Dark : ChartEditorTheme.Light);
  }

  @:bind(preferencesThemeMusic, UIEvent.CHANGE)
  function onChange_preferencesThemeMusic(_):Void
  {
    if (!listening) return;
    assetEditorState.setThemeMusicEnabled(preferencesThemeMusic.selected);
  }

  @:bind(preferencesUIScale, UIEvent.CHANGE)
  function onChange_preferencesUIScale(_):Void
  {
    if (!listening) return;
    assetEditorState.uiScale = Math.round(preferencesUIScale.pos) / 100.0;
    Save.instance.chartEditorUIScale.value = assetEditorState.uiScale;
    refreshUIScaleLabel();
  }
}
#end
