package funkin.ui.debug.asseteditor.handlers;

#if FEATURE_ASSET_EDITOR
import funkin.data.animation.AnimationData.UnnamedAnimationData;
import funkin.data.notestyle.NoteStyleData;
import funkin.data.notestyle.NoteStyleData.NoteStyleAssetData;
import funkin.data.notestyle.NoteStyleData.NoteStyleAssetsData;
import funkin.ui.debug.asseteditor.AssetEditorState;
import funkin.ui.debug.asseteditor.AssetEditorObject;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.play.notes.notestyle.NoteStyle;
import funkin.play.notes.Strumline;
import flixel.group.FlxSpriteGroup;
import flixel.FlxG;
import funkin.ui.FullScreenScaleMode;
import funkin.Preferences;
import funkin.util.Constants;
import funkin.ui.debug.asseteditor.commands.PlaceObjectCommand;

/**
 * Handles the data of notestyles in the Asset Editor.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class AssetEditorNoteStyleDataHandler
{
  /** Open an existing style as an independent editable copy. */
  public static function selectNoteStyle(state:AssetEditorState, id:String):Void
  {
    var object = getNoteStyleObject(state, id);
    if (object == null)
    {
      var style = NoteStyleRegistry.instance.fetchEntry(id);
      if (style == null) return;
      var data:NoteStyleData = haxe.Json.parse(haxe.Json.stringify(style._data));
      object = makePreview(id, data);
      state.addObject(object);
    }
    state.setSelection([object]);
  }

  static function makePreview(id:String, data:NoteStyleData):AssetEditorObject
  {
    var group = new FlxSpriteGroup(0, 0);
    var object = new AssetEditorObject(NOTESTYLE, id, group, data);
    rebuildPreview(object);
    return object;
  }

  public static function rebuildPreview(object:AssetEditorObject):Void
  {
    if (object.noteStyleData == null) return;
    var group:FlxSpriteGroup = cast object.sprite;
    final cutoutSize = FullScreenScaleMode.gameCutoutSize.x / 2.5;

    // Clear the previous preview members before rebuilding either line.
    for (member in group.members.copy())
    {
      if (member == null) continue;
      group.remove(member, true);
      member.destroy();
    }

    // Show the default Funkin Strumline as a separate, semi-transparent reference.
    // Use a copy so editing the selected NoteStyle never changes the registry entry.
    if (object.id != 'funkin')
    {
      var referenceEntry = NoteStyleRegistry.instance.fetchEntry('funkin');
      if (referenceEntry != null)
      {
        var referenceData:NoteStyleData = haxe.Json.parse(haxe.Json.stringify(referenceEntry._data));
        var referenceStyle = new NoteStyle('funkin', null);
        referenceStyle._data = referenceData;
        var referenceLine = new AssetEditorNoteStylePreview(referenceStyle);
        var referenceOffsets = referenceStyle.getStrumlineOffsets();
        var referenceBaseY = Preferences.downscroll
          ? FlxG.height - referenceLine.height - Constants.STRUMLINE_Y_OFFSET
          : Constants.STRUMLINE_Y_OFFSET;

        referenceLine.x = (FlxG.width / 2 + Constants.STRUMLINE_X_OFFSET) - (cutoutSize / 2.0)
          + referenceOffsets[0];
        referenceLine.y = referenceBaseY + referenceOffsets[1];
        var referenceScale = referenceStyle.getStrumlineScale();
        referenceLine.scale.set(referenceScale, referenceScale);
        referenceLine.setNoteSpacing(1);
        referenceLine.alpha = 0.6;
        referenceLine.visible = object.noteStyleReferenceVisible;
        group.add(referenceLine);
      }
    }

    // The editable Strumline is always added last and remains fully opaque.
    var style = new NoteStyle(object.id, null);
    style._data = object.noteStyleData;
    var line = new AssetEditorNoteStylePreview(style);
    var offsets = style.getStrumlineOffsets();
    var baseX = (FlxG.width / 2 + Constants.STRUMLINE_X_OFFSET) - (cutoutSize / 2.0);
    var baseY = Preferences.downscroll
      ? FlxG.height - line.height - Constants.STRUMLINE_Y_OFFSET
      : Constants.STRUMLINE_Y_OFFSET;

    line.x = baseX + offsets[0];
    line.y = baseY + offsets[1];
    var strumlineScale = style.getStrumlineScale();
    line.scale.set(strumlineScale, strumlineScale);
    line.setNoteSpacing(1);
    line.alpha = 1.0;
    group.add(line);
  }

  /** Toggle the default reference Strumline without changing NoteStyle data. */
  public static function setReferenceVisible(object:AssetEditorObject, visible:Bool):Void
  {
    if (object == null || object.category != NOTESTYLE) return;
    object.noteStyleReferenceVisible = visible;

    var group:FlxSpriteGroup = cast object.sprite;
    // The reference is the first member; keep its alpha fixed at 0.6
    // regardless of how often visibility is toggled.
    if (group.members.length > 1 && group.members[0] != null)
    {
      group.members[0].alpha = 0.6;
      group.members[0].visible = visible;
    }
  }

  public static function createNoteStyle(state:AssetEditorState, id:String, data:NoteStyleData):Void
  {
    var object = makePreview(id, data);
    state.addObject(object);
    state.createdNoteStyles.set(id, object);
    state.setSelection([object]);
  }

  public static function removeCreatedNoteStyle(state:AssetEditorState, id:String):Void
  {
    var object = state.createdNoteStyles.get(id);
    if (object == null) return;
    state.setSelection(state.selectedObjects.filter(item -> item != object));
    state.removeObject(object);
    state.createdNoteStyles.remove(id);
  }

  public static function makeNoteStyleData(name:String, author:String, fallback:Null<String>):NoteStyleData
  {
    return {version: Std.string(NoteStyleRegistry.NOTE_STYLE_DATA_VERSION), name: name, author: author, fallback: fallback, assets: {}};
  }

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
   * Find a placed Note Style object by its ID.
   */
  public static function getNoteStyleObject(state:AssetEditorState, noteStyleId:String):Null<AssetEditorObject>
  {
    for (object in state.placedObjects)
    {
      if (object.category == NOTESTYLE && object.id == noteStyleId)
      {
        return object;
      }
    }

    return null;
  }

  /**
   * Get the editable data belonging to a placed Note Style.
   */
  public static function editNoteStyleData(state:AssetEditorState, noteStyleId:String):Null<NoteStyleData>
  {
    var object = getNoteStyleObject(state, noteStyleId);

    return object?.noteStyleData;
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
    var object = getNoteStyleObject(state, noteStyleId);
    if (object != null) rebuildPreview(object);
  }
}

private class AssetEditorNoteStylePreview extends Strumline
{
  public function new(style:NoteStyle)
  {
    super(style, true);
  }

  override public function updateNotes():Void {}
}
#end
