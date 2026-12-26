package funkin.ui.debug.asseteditor.handlers;

#if FEATURE_ASSET_EDITOR
import funkin.data.animation.AnimationData.UnnamedAnimationData;
import funkin.data.notestyle.NoteStyleData;
import funkin.data.notestyle.NoteStyleData.NoteStyleAssetData;
import funkin.data.notestyle.NoteStyleData.NoteStyleAssetsData;
import funkin.ui.debug.asseteditor.AssetEditorState;
import funkin.ui.debug.asseteditor.AssetEditorObject;

/**
 * Handles the data of notestyles in the Asset Editor.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class AssetEditorNoteStyleDataHandler
{
  public static function newAnimation(?prefix:String):UnnamedAnimationData
  {
    return {
      prefix: prefix ?? '',
      assetPath: null,
      offsets: [0.0, 0.0],
      looped: false,
      flipX: false,
      flipY: false,
      frameRate: 24,
      frameIndices: [],
      animType: 'framelabel',
      renderType: ''
    };
  }

  public static function newAsset<T>(assetPath:String, ?data:T):NoteStyleAssetData<T>
  {
    return {
      assetPath: assetPath,
      scale: 1.0,
      offsets: [0.0, 0.0],
      renderType: 'sparrow',
      isPixel: false,
      alpha: 1.0,
      animated: false,
      data: data
    };
  }

  public static function getIndicesText(anim:UnnamedAnimationData):String
  {
    return AssetEditorCharacterDataHandler.formatFrameIndices(anim.frameIndices);
  }

  public static function setIndices(anim:UnnamedAnimationData, text:String):Bool
  {
    var indices = AssetEditorCharacterDataHandler.parseFrameIndices(text);

    if (indices == null)
      return false;

    anim.frameIndices = indices;
    return true;
  }

  public static function usesDefault(assets:NoteStyleAssetsData, key:String):Bool
  {
    return Reflect.field(assets, key) == null;
  }

  public static function setUseDefault(assets:NoteStyleAssetsData, key:String, useDefault:Bool, createLocal:Void->Dynamic):Void
  {
    if (useDefault)
    {
      Reflect.deleteField(assets, key);
    }
    else if (Reflect.field(assets, key) == null)
    {
      Reflect.setField(assets, key, createLocal());
    }
  }

  public static function setAssetOffsets<T>(asset:NoteStyleAssetData<T>, x:Float, y:Float):Void
  {
    asset.offsets = [x, y];
  }

  /**
   * Get the editable data belonging to a Notestyle.
   */
  public static function editNoteStyleData(state:AssetEditorState, noteStyleId:String):Null<NoteStyleData>
  {
    return state.createdNoteStyles.get(noteStyleId);
  }
  
  /**
   * Create an independent JSON snapshot.
   */
  public static function snapshot(data:NoteStyleData):String
  {
    return haxe.Json.stringify(data);
  }

  /**
   * Restore a snapshot without replacing the root data reference.
   * Requires the noteStyleData field added to AssetEditorObject.
   */
  public static function applyNoteStyleSnapshot(state:AssetEditorState, noteStyleId:String, json:String):Void
  {
    var data = editNoteStyleData(state, noteStyleId);

    if (data == null) return;

    var restored:Dynamic;

    try
    {
      restored = haxe.Json.parse(json);
    }
    catch (e:Dynamic)
    {
      trace('Failed to restore Note Style snapshot: $e');
      return;
    }

    if (restored == null)
      return;

    // Remove old fields, including optional assets that may
    // no longer exist in the restored snapshot.
    for (field in Reflect.fields(data))
    {
      if (!Reflect.hasField(restored, field)) Reflect.deleteField(data, field);
    }

    // Copy the restored fields into the existing object.
    for (field in Reflect.fields(restored))
    {
      Reflect.setField(data, field, Reflect.field(restored, field));
    }
  }
}
#end
