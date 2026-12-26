package funkin.util.file;

import funkin.ui.transition.Transition;

/**
 * Opens the game's own files in what handles them, like when the game is launched with one.
 */
class FunkinFileOpener
{
  /**
   * Whether this build has something that opens a file type.
   */
  public static function canOpen(type:FunkinFileType):Bool
  {
    return switch (type)
    {
      case CHART:
        #if (FEATURE_CHART_EDITOR || sys) true #else false #end;
      case STAGE:
        #if (FEATURE_ASSET_EDITOR || FEATURE_STAGE_EDITOR) true #else false #end;
      case CHARACTER:
        #if FEATURE_ASSET_EDITOR true #else false #end;
      case NOTESTYLE:
        #if FEATURE_ASSET_EDITOR true #else false #end;
      case MOD:
        #if sys true #else false #end;
    };
  }

  /**
   * Opens a file in what handles it.
   * @return Whether the file is one this build can open.
   */
  public static function open(path:String):Bool
  {
    var type:Null<FunkinFileType> = FunkinFileType.fromPath(path);
    if (type == null || !canOpen(type)) return false;

    switch (type)
    {
      case CHART:
        openChart(path);
      case STAGE:
        openStage(path);
      case CHARACTER:
        openCharacter(path);
      case NOTESTYLE:
        openNotestyle(path);
      case MOD:
        installMod(path);
    }
    return true;
  }

  static function openChart(path:String):Void
  {
    #if FEATURE_CHART_EDITOR
    var params = {
      loadFromPath: path,
    };
    Transition.switchState(() -> new funkin.ui.debug.charting.ChartEditorState(params), {
      assetQuery: funkin.ui.debug.charting.ChartEditorState.queryAssets.bind(_, params),
      transition: BlackScreen(None, Fade(South))
    });
    #elseif sys
    Transition.switchState(() -> new funkin.ui.debug.playtest.ChartPlaytestMenu(path), {
      assetQuery: Transition.NO_ASSETS,
      transition: BlackScreen(None, Fade(South))
    });
    #end
  }

  static function openStage(path:String):Void
  {
    #if FEATURE_ASSET_EDITOR
    openInAssetEditor(path);
    #elseif FEATURE_STAGE_EDITOR
    Transition.switchState(() -> new funkin.ui.debug.stageeditor.StageEditorState({fnfsTargetPath: path}), {
      assetQuery: Transition.NO_ASSETS,
      transition: BlackScreen(None, Fade(South))
    });
    #end
  }

  static function openCharacter(path:String):Void
  {
    #if FEATURE_ASSET_EDITOR
    openInAssetEditor(path);
    #end
  }

  static function openNotestyle(path:String):Void
  {
    #if FEATURE_ASSET_EDITOR
    openInAssetEditor(path);
    #end
  }

  #if FEATURE_ASSET_EDITOR
  static function openInAssetEditor(path:String):Void
  {
    Transition.switchState(() -> new funkin.ui.debug.asseteditor.AssetEditorState({openPath: path}), {
      assetQuery: Transition.NO_ASSETS,
      transition: BlackScreen(None, Fade(South))
    });
  }
  #end

  static function installMod(path:String):Void
  {
    funkin.ui.modmenu.ModMenuState.pendingArchivePaths.push(path);
    Transition.switchState(() -> new funkin.ui.modmenu.ModMenuState(), {
      assetQuery: funkin.ui.modmenu.ModMenuState.queryAssets,
      transition: BlackScreen(None, Fade(South))
    });
  }
}
