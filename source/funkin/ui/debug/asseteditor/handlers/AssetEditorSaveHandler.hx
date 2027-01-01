package funkin.ui.debug.asseteditor.handlers;

#if FEATURE_ASSET_EDITOR
import funkin.data.animation.AnimationData;
import funkin.data.character.CharacterData;
import funkin.data.character.CharacterRegistry;
import funkin.data.notestyle.NoteStyleData;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.data.stage.StageData;
import funkin.data.stage.StageRegistry;
import funkin.ui.debug.asseteditor.AssetEditorCharacterTexture;
import funkin.ui.debug.asseteditor.AssetEditorObject;
import funkin.assets.Assets;
import funkin.assets.Paths;
import funkin.assets.Paths.AssetPath;
import funkin.save.Save;
import funkin.util.FileUtil;
import haxe.io.Bytes;
import haxe.io.Path;
import haxe.ui.containers.dialogs.Dialog.DialogButton;
import haxe.ui.containers.dialogs.Dialogs;
import haxe.ui.containers.dialogs.MessageBox.MessageBoxType;
import haxe.ui.containers.menus.Menu;
import haxe.ui.containers.menus.MenuItem;
import haxe.ui.notifications.NotificationManager;
import haxe.ui.notifications.NotificationData.NotificationActionData;
import haxe.ui.notifications.NotificationType;
#if sys
import sys.FileSystem;
import sys.io.File;
#end

/**
 * Handles saving and opening objects in the Asset Editor.
 */
@:nullSafety
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class AssetEditorSaveHandler
{
  /**
   * Save the selected object.
   * @param saveAs Whether to always ask where to save it.
   * @param toFolder Whether to save it as a JSON with its textures in a folder.
   */
  public static function saveSelection(state:AssetEditorState, saveAs:Bool, toFolder:Bool = false):Void
  {
    var object:Null<AssetEditorObject> = AssetEditorSelectionHandler.getSelectedObject(state);
    if (object == null)
    {
      notify(state, 'Nothing to Save', 'Select an object to save it.', Warning);
      return;
    }

    switch (object.category)
    {
      case CHARACTER:
        saveCharacter(state, object.id, saveAs, toFolder);
      case STAGE:
        saveStage(state, object.id, saveAs, toFolder);
      case NOTESTYLE:
        saveNoteStyle(state, object, saveAs, toFolder);
    }
  }

  static function saveNoteStyle(state:AssetEditorState, object:AssetEditorObject, saveAs:Bool, toFolder:Bool):Void
  {
    if (object.noteStyleData == null) return;
    var path:Null<String> = state.noteStyleSavePaths.get(object.id);
    if (!saveAs && !toFolder && path != null)
    {
      writeNoteStyle(state, object, path);
      return;
    }

    if (toFolder)
    {
      FileUtil.browseForDirectory('Save Note Style To Folder', folder -> writeNoteStyle(state, object, Path.join([folder, '${object.id}.json'])), null, path != null ? Path.directory(path) : null);
      return;
    }

    FileUtil.browseForSaveFile('Save Note Style As', [FileUtil.FILE_FILTER_FNFN, FileUtil.FILE_FILTER_JSON], function(selectedPath:String)
    {
      if (!isArchive(selectedPath, 'fnfn') && !isArchive(selectedPath, 'json')) selectedPath += '.fnfn';
      writeNoteStyle(state, object, selectedPath);
    }, null, path != null && isArchive(path, 'fnfn') ? path : '${object.id}.fnfn');
  }

  static function writeNoteStyle(state:AssetEditorState, object:AssetEditorObject, path:String):Void
  {
    var data = object.noteStyleData;
    if (data == null) return;

    try
    {
      if (isArchive(path, 'fnfn'))
      {
        writeArchive(path, object.id, jsonPath -> writeNoteStyleJson(object, jsonPath));
      }
      else
      {
        writeNoteStyleJson(object, path);
      }
    }
    catch (e:Dynamic)
    {
      notify(state, 'Couldn\'t Save Note Style', 'Failed to save "${object.id}": $e', Error);
      return;
    }
    state.noteStyleSavePaths.set(object.id, path);
    notify(state, 'Note Style Saved', 'Saved "${object.id}" to $path', Success);
  }

  /**
   * Write a Note Style JSON and its explicitly defined textures beside it.
   * Work on a copy so exporting does not change the editor's asset paths.
   */
  static function writeNoteStyleJson(object:AssetEditorObject, path:String):Void
  {
    var data:Null<NoteStyleData> = object.noteStyleData;
    if (data == null) throw 'The Note Style no longer exists.';
    var saved:NoteStyleData = haxe.Json.parse(haxe.Json.stringify(data));
    var folder:String = Path.directory(path);
    var baseFolder:String = 'gameplay/notestyles/${object.id}';
    var copied:Map<String, String> = [];

    // All asset entries share assetPath and renderType, but their data differs.
    for (field in Reflect.fields(saved.assets))
    {
      var asset:Dynamic = Reflect.field(saved.assets, field);
      if (asset == null || asset.assetPath == null || asset.assetPath == '') continue;
      var original:String = asset.assetPath;

      var kind:String = switch (field)
      {
        case 'note' | 'noteStrumline' | 'holdNote' | 'noteSplash': 'sparrow';
        default: 'image';
      };
      var cacheKey:String = '$kind:$original';
      var copiedPath:Null<String> = copied.get(cacheKey);
      if (copiedPath == null)
      {
        copiedPath = copyGameTexture(original, baseFolder, kind, folder);
        copied.set(cacheKey, copiedPath);
      }
      asset.assetPath = copiedPath;
    }

    FileUtil.writeStringToPath(path, haxe.Json.stringify(saved, null, '  '), Force);
  }

  /**
   * Save a character, asking where if it wasn't saved before.
   */
  static function saveCharacter(state:AssetEditorState, charId:String, saveAs:Bool, toFolder:Bool):Void
  {
    var path:Null<String> = state.characterSavePaths.get(charId);
    if (!saveAs && !toFolder && path != null)
    {
      writeCharacter(state, charId, path);
      return;
    }

    if (toFolder)
    {
      FileUtil.browseForDirectory('Save Character To Folder', folder -> writeCharacter(state, charId, Path.join([folder, '$charId.json'])), null,
        path != null ? Path.directory(path) : null);
      return;
    }

    FileUtil.browseForSaveFile('Save Character As', [FileUtil.FILE_FILTER_FNFCHAR], function(selectedPath:String)
    {
      if (!isArchive(selectedPath, Constants.EXT_CHARACTER)) selectedPath += '.${Constants.EXT_CHARACTER}';
      writeCharacter(state, charId, selectedPath);
    }, null, path != null && isArchive(path, Constants.EXT_CHARACTER) ? path : '$charId.${Constants.EXT_CHARACTER}');
  }

  /**
   * Save a character to a `.fnfchar`, or as a JSON with its textures beside it.
   */
  static function writeCharacter(state:AssetEditorState, charId:String, path:String):Void
  {
    try
    {
      if (isArchive(path, Constants.EXT_CHARACTER)) writeArchive(path, charId, jsonPath -> writeCharacterJson(state, charId, jsonPath));
      else
        writeCharacterJson(state, charId, path);
    }
    catch (e:Dynamic)
    {
      notify(state, 'Couldn\'t Save Character', 'Failed to save "$charId": $e', Error);
      return;
    }

    state.characterSavePaths.set(charId, path);
    AssetEditorCharacterDataHandler.markCharacterSaved(state, charId);
    notify(state, 'Character Saved', 'Saved "$charId" to $path', Success);
  }

  /**
   * Write a character's JSON, with its textures beside it.
   */
  static function writeCharacterJson(state:AssetEditorState, charId:String, path:String):Void
  {
    var data:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(charId);
    if (data == null) throw 'The character no longer exists.';

    var saved:CharacterData = data;
    var texture:Null<AssetEditorCharacterTexture> = state.createdCharacterTextures.get(charId);
    if (texture != null)
    {
      var copy:Null<CharacterData> = AssetEditorCharacterDataHandler.cloneCharacterData(data, charId);
      if (copy == null) throw 'Couldn\'t copy the character data.';
      saved = copy;

      var folder:String = Path.directory(path);
      saved.assetPath = getKeptAssetPath(state, texture, folder) ?? texture.copyTo(folder);
      for (extra in state.createdCharacterExtraTextures.get(charId) ?? [])
      {
        var copiedPath:String = getKeptAssetPath(state, extra, folder) ?? extra.copyTo(folder);
        for (anim in saved.animations ?? [])
        {
          if (anim.assetPath == extra.path) anim.assetPath = copiedPath;
        }
      }
    }
    else
    {
      var copy:Null<CharacterData> = AssetEditorCharacterDataHandler.cloneCharacterData(data, charId);
      if (copy == null) throw 'Couldn\'t copy the character data.';
      saved = copy;
      copyGameCharacterTextures(state, charId, data, saved, Path.directory(path));
    }

    FileUtil.writeStringToPath(path, saved.serialize(true), Force);
  }

  /**
   * Copy a character's textures from the game's assets into a folder, and update the saved data to point to them.
   */
  static function copyGameCharacterTextures(state:AssetEditorState, charId:String, data:CharacterData, saved:CharacterData, folder:String):Void
  {
    var owner:String = state.createdVariations.exists(charId) ? (data.variation?.parent ?? charId) : charId;
    var baseFolder:String = 'gameplay/characters/$owner';
    var renderType:Null<CharacterRenderType> = data.renderType;
    var mainKind:String = AssetEditorCharacterDataHandler.isAtlasRenderType(renderType) ? 'animateatlas' : (renderType == CharacterRenderType.Packer ? 'packer' : 'sparrow');

    var copied:Map<String, String> = [];
    var mainPath:Null<String> = data.assetPath;
    if (mainPath != null)
    {
      saved.assetPath = copyGameTexture(mainPath, baseFolder, mainKind, folder);
      copied.set(mainPath, saved.assetPath);
    }

    for (i => anim in data.animations ?? [])
    {
      var animPath:Null<String> = anim.assetPath;
      var savedAnim:Null<AnimationData> = (saved.animations ?? [])[i];
      if (animPath == null || savedAnim == null) continue;
      var copiedPath:Null<String> = copied.get(animPath);
      if (copiedPath == null)
      {
        var kind:String = AssetEditorCharacterDataHandler.isAtlasAnimation(data, anim) ? 'animateatlas' : 'sparrow';
        copiedPath = copyGameTexture(animPath, baseFolder, kind, folder);
        copied.set(animPath, copiedPath);
      }
      savedAnim.assetPath = copiedPath;
    }
  }

  /**
   * Save a stage, asking where if it wasn't saved before.
   */
  static function saveStage(state:AssetEditorState, stageId:String, saveAs:Bool, toFolder:Bool):Void
  {
    var path:Null<String> = state.stageSavePaths.get(stageId);
    if (!saveAs && !toFolder && path != null)
    {
      writeStage(state, stageId, path);
      return;
    }

    if (toFolder)
    {
      FileUtil.browseForDirectory('Save Stage To Folder', folder -> writeStage(state, stageId, Path.join([folder, '$stageId.json'])), null,
        path != null ? Path.directory(path) : null);
      return;
    }

    FileUtil.browseForSaveFile('Save Stage As', [FileUtil.FILE_FILTER_FNFS], function(selectedPath:String)
    {
      if (!isArchive(selectedPath, Constants.EXT_STAGE)) selectedPath += '.${Constants.EXT_STAGE}';
      writeStage(state, stageId, selectedPath);
    }, null, path != null && isArchive(path, Constants.EXT_STAGE) ? path : '$stageId.${Constants.EXT_STAGE}');
  }

  /**
   * Save a stage to a `.fnfs`, or as a JSON with its textures beside it.
   */
  static function writeStage(state:AssetEditorState, stageId:String, path:String):Void
  {
    try
    {
      if (isArchive(path, Constants.EXT_STAGE)) writeArchive(path, stageId, jsonPath -> writeStageJson(state, stageId, jsonPath));
      else
        writeStageJson(state, stageId, path);
    }
    catch (e:Dynamic)
    {
      notify(state, 'Couldn\'t Save Stage', 'Failed to save "$stageId": $e', Error);
      return;
    }

    state.stageSavePaths.set(stageId, path);
    addRecentStageFile(state, path);
    notify(state, 'Stage Saved', 'Saved "$stageId" to $path', Success);
  }

  /**
   * Write a stage's JSON, with its props' textures beside it.
   */
  static function writeStageJson(state:AssetEditorState, stageId:String, path:String):Void
  {
    var data:Null<StageData> = StageRegistry.instance.fetchEntry(stageId)?._data;
    if (data == null) throw 'The stage no longer exists.';

    var saved:Null<StageData> = AssetEditorStageHandler.cloneStageData(data, stageId);
    if (saved == null) throw 'Couldn\'t copy the stage data.';

    var folder:String = Path.directory(path);
    for (prop in saved.props)
    {
      if (prop.assetPath.startsWith('#')) continue;
      prop.assetPath = AssetEditorStageHandler.isExternalPropAsset(prop.assetPath) ? copyExternalPropTexture(state, prop, folder) : copyGamePropTexture(prop,
        stageId, folder);
    }

    FileUtil.writeStringToPath(path, saved.serialize(true), Force);
  }

  /**
   * Whether a path has the given archive extension.
   */
  static function isArchive(path:String, extension:String):Bool
  {
    return Path.extension(path).toLowerCase() == extension;
  }

  /**
   * Make an empty folder in the temp directory.
   */
  static function makeTempFolder(kind:String):String
  {
    var folder:String = Path.join([
      FileUtil.getTempDir() ?? '',
      'asset-editor',
      '$kind-${funkin.util.DateUtil.generateTimestamp()}-${Std.random(1000000)}'
    ]);
    FileUtil.createDirIfNotExists(folder);
    return folder;
  }

  /**
   * Write an archive of an object's JSON and textures.
   * @param id The object's ID, which names the JSON.
   * @param writeJson Writes the JSON at the path given, with its textures beside it.
   */
  static function writeArchive(path:String, id:String, writeJson:String->Void):Void
  {
    var staging:String = makeTempFolder('save');
    try
    {
      writeJson(Path.join([staging, '$id.json']));
      var entries:Array<haxe.zip.Entry> = [];
      addFolderToZIP(staging, '', entries);
      FileUtil.writeBytesToPath(path, FileUtil.createZIPFromEntries(entries), Force);
    }
    catch (e:Dynamic)
    {
      FileUtil.deleteDir(staging, true);
      throw e;
    }
    FileUtil.deleteDir(staging, true);
  }

  static function addFolderToZIP(folder:String, prefix:String, entries:Array<haxe.zip.Entry>):Void
  {
    for (name in FileUtil.readDir(folder))
    {
      var fullPath:String = Path.join([folder, name]);
      if (FileUtil.directoryExists(fullPath)) addFolderToZIP(fullPath, '$prefix$name/', entries);
      else
        entries.push(FileUtil.makeZIPEntryFromBytes('$prefix$name', FileUtil.readBytesFromPath(fullPath)));
    }
  }

  /**
   * Unpack an archive to a temp folder.
   * @return The path of the JSON at the root of the archive.
   */
  static function unpackArchive(path:String, extension:String):String
  {
    if (!isArchive(path, extension)) return path;

    var folder:String = makeTempFolder('open');
    var jsonNames:Array<String> = [];
    for (entry in FileUtil.readZIPFromPath(path))
    {
      if (entry == null || entry.data == null) continue;
      var name:String = Path.normalize(entry.fileName);
      if (name.length == 0 || name.endsWith('/')) continue;
      if (Path.isAbsolute(name) || name.split('/').contains('..')) throw 'The archive has an invalid file path "${entry.fileName}".';

      var outputPath:String = Path.join([folder, name]);
      FileUtil.createDirIfNotExists(Path.directory(outputPath));
      FileUtil.writeBytesToPath(outputPath, entry.data, Force);
      if (!name.contains('/') && Path.extension(name).toLowerCase() == 'json') jsonNames.push(name);
    }

    if (jsonNames.length == 0) throw 'The archive has no JSON data at its root.';
    // With several JSONs at the root, prefer the one named after the archive.
    var preferred:String = '${Path.withoutExtension(Path.withoutDirectory(path))}.json';
    return Path.join([folder, jsonNames.contains(preferred) ? preferred : jsonNames[0]]);
  }

  /**
   * Whether the editor can open this archive or a standalone Note Style JSON.
   */
  public static function canOpenFile(state:AssetEditorState, path:String):Bool
  {
    return FileUtil.fileExists(path) && (isArchive(path, Constants.EXT_CHARACTER) || isArchive(path, Constants.EXT_STAGE) || isArchive(path, 'fnfn') || isNoteStyleJson(path));
  }

  /**
   * Open a file by its extension.
   * @return Whether it's a file the editor can open.
   */
  public static function openFile(state:AssetEditorState, path:String, rememberPath:Bool = true):Bool
  {
    path = Path.normalize(path);
    if (isArchive(path, Constants.EXT_CHARACTER))
    {
      openCharacter(state, path, rememberPath);
      return true;
    }
    if (isArchive(path, Constants.EXT_STAGE))
    {
      openStage(state, path, rememberPath);
      return true;
    }
    if (isArchive(path, 'fnfn') || isNoteStyleJson(path))
    {
      openNoteStyle(state, path, rememberPath);
      return true;
    }
    notify(state, 'Couldn\'t Open File', 'Only .${Constants.EXT_CHARACTER}, .${Constants.EXT_STAGE} and .fnfn archives or Note Style .json files can be opened here.', Warning);
    return false;
  }

  /** Identify standalone Note Style JSON before routing it to the Note Style loader. */
  static function isNoteStyleJson(path:String):Bool
  {
    if (!isArchive(path, 'json')) return false;
    try
    {
      var raw:Dynamic = haxe.Json.parse(FileUtil.readStringFromPath(path));
      if (raw == null || !Reflect.hasField(raw, 'assets') || !Reflect.hasField(raw, 'name') || !Reflect.hasField(raw, 'author')) return false;
      var assets:Dynamic = Reflect.field(raw, 'assets');
      if (assets == null) return false;
      // Note Styles have an assets object, unlike character and stage data.
      return NoteStyleRegistry.instance.parseEntryDataRaw(FileUtil.readStringFromPath(path), Path.withoutDirectory(path)) != null;
    }
    catch (e:Dynamic)
    {
      return false;
    }
  }

  /** Open a Note Style archive or standalone JSON. */
  static function openNoteStyle(state:AssetEditorState, path:String, rememberPath:Bool = true):Void
  {
    var jsonPath:String;
    var data:Null<NoteStyleData>;
    try
    {
      jsonPath = unpackArchive(path, 'fnfn');
      data = NoteStyleRegistry.instance.parseEntryDataRaw(FileUtil.readStringFromPath(jsonPath), Path.withoutDirectory(jsonPath));
      if (data == null) throw 'The file is not valid Note Style data.';

      // Resolve exported texture paths relative to the extracted JSON, as with stages.
      var folder:String = Path.directory(jsonPath);
      #if sys
      for (field in Reflect.fields(data.assets))
      {
        var asset:Dynamic = Reflect.field(data.assets, field);
        if (asset == null || asset.assetPath == null) continue;
        var original:String = asset.assetPath;
        if (Path.isAbsolute(original) || original.startsWith('#')) continue;
        var local:String = Path.join([folder, original]);
        if (FileSystem.exists('$local.png') || FileSystem.exists(local))
        {
          state.openedTextureAssetPaths.set(Path.normalize(local), original);
          asset.assetPath = local;
        }
      }
      #end
    }
    catch (e:Dynamic)
    {
      notify(state, 'Couldn\'t Open Note Style', 'Failed to read "$path": $e', Error);
      return;
    }
    if (data == null) return;
    var opened:NoteStyleData = data;
    var id:String = Path.withoutExtension(Path.withoutDirectory(jsonPath));
    var existing:Null<AssetEditorObject> = AssetEditorNoteStyleDataHandler.getNoteStyleObject(state, id);
    if (existing == null)
    {
      AssetEditorNoteStyleDataHandler.createNoteStyle(state, id, opened);
      if (rememberPath) state.noteStyleSavePaths.set(id, path);
      return;
    }
    Dialogs.messageBox('Replace "$id" with the opened file?', 'Open Note Style', MessageBoxType.TYPE_YESNO, true, function(button:DialogButton)
    {
      if (button != DialogButton.YES || state.criticalFailure) return;
      AssetEditorNoteStyleDataHandler.applyNoteStyleSnapshot(state, id, haxe.Json.stringify(opened));
      state.setSelection([existing]);
      if (rememberPath) state.noteStyleSavePaths.set(id, path);
    });
  }

  /**
   * Put a stage file at the top of the `File > Open Recent` menu.
   */
  static function addRecentStageFile(state:AssetEditorState, path:String):Void
  {
    var files:Array<String> = Save.instance.assetEditorPreviousStageFiles.value.copy();
    files.remove(path);
    files.unshift(path);
    while (files.length > Constants.MAX_PREVIOUS_WORKING_FILES) files.pop();
    Save.instance.assetEditorPreviousStageFiles.value = files;
    Save.system.flush();
    populateOpenRecentMenu(state);
  }

  /**
   * Fill the `File > Open Recent` menu.
   */
  public static function populateOpenRecentMenu(state:AssetEditorState):Void
  {
    var menu:Null<Menu> = state.menubarOpenRecent;
    if (menu == null) return;

    #if sys
    menu.removeAllComponents();
    var files:Array<String> = Save.instance.assetEditorPreviousStageFiles.value;
    for (path in files)
    {
      var item:MenuItem = new MenuItem();
      item.text = path;
      item.onClick = _ -> openStage(state, path);
      item.disabled = !FileUtil.fileExists(path);
      menu.addComponent(item);
    }
    menu.disabled = files.length == 0;
    #else
    menu.hide();
    #end
  }

  /**
   * Copy a texture picked from disk next to the saved JSON.
   * @return The prop's new `assetPath`, relative to the folder.
   */
  static function copyExternalPropTexture(state:AssetEditorState, prop:StageDataProp, folder:String):String
  {
    var inside:Null<String> = getPathInside(prop.assetPath, folder);
    if (inside != null) return state.openedTextureAssetPaths.get(Path.normalize(prop.assetPath)) ?? inside;

    if ((prop.animations ?? []).length > 0)
    {
      return AssetEditorStageHandler.getExternalPropTexture(state, prop.assetPath, (prop.animType ?? 'sparrow').toLowerCase()).copyTo(folder);
    }

    var name:String = Path.withoutDirectory(prop.assetPath);
    writeFile(Path.join([folder, '$name.png']), () -> readBytes('${prop.assetPath}.png'));
    return name;
  }

  /**
   * Copy a texture from the game's assets next to the saved JSON.
   * @return The prop's new `assetPath`, relative to the folder.
   */
  static function copyGamePropTexture(prop:StageDataProp, stageId:String, folder:String):String
  {
    var kind:String = (prop.animations ?? []).length > 0 ? (prop.animType ?? 'sparrow').toLowerCase() : 'image';
    return copyGameTexture(prop.assetPath, 'gameplay/stages/$stageId', kind, folder);
  }

  /**
   * Copy a texture from the game's assets into a folder.
   * @param assetPath The asset path, as the data gives it.
   * @param baseFolder The folder the asset path is relative to, like the game loads it.
   * @param kind `image`, `sparrow`, `packer` or `animateatlas`.
   * @return The texture's path relative to the folder.
   */
  static function copyGameTexture(assetPath:String, baseFolder:String, kind:String, folder:String):String
  {
    var isAtlas:Bool = kind == 'animateatlas';

    // Found the same way the game loads it.
    var key:String = Paths.stripLibrary(isAtlas ? Paths.formatRelative(assetPath, baseFolder) : Paths.formatRelative(assetPath, baseFolder, 'png'));
    var name:String = key.startsWith('$baseFolder/') ? key.substr(baseFolder.length + 1) : Path.withoutDirectory(key);

    if (isAtlas)
    {
      var source:String = Paths.animateAtlas(key, false).toString();
      var files:Array<AssetPath> = Assets.listInPath('$source/', null, false);
      if (files.length == 0) throw 'Couldn\'t find the texture atlas "$assetPath".';
      for (file in files)
      {
        var relative:String = file.toString().substr(source.length + 1);
        writeFile(Path.join([folder, name, relative]), () -> Assets.getBytes(file));
      }
      return name;
    }

    var extensions:Array<String> = ['png'];
    if (kind != 'image') extensions.push(kind == 'packer' ? 'txt' : 'xml');
    for (extension in extensions)
    {
      var file:AssetPath = Paths.file(key, extension, false);
      if (!file.exists()) throw 'Couldn\'t find "${file.toString()}".';
      writeFile(Path.join([folder, '$name.$extension']), () -> Assets.getBytes(file));
    }
    return name;
  }

  /**
   * The part of a path inside a folder, or `null` if it isn't in it.
   */
  static function getPathInside(path:String, folder:String):Null<String>
  {
    var prefix:String = Path.addTrailingSlash(Path.normalize(folder));
    var normalized:String = Path.normalize(path);
    return normalized.startsWith(prefix) ? normalized.substr(prefix.length) : null;
  }

  /**
   * Write a file, unless it already exists.
   */
  static function writeFile(path:String, getBytes:Void->Bytes):Void
  {
    #if sys
    if (FileSystem.exists(path)) return;
    var directory:String = Path.directory(path);
    if (directory.length > 0 && !FileSystem.exists(directory)) FileSystem.createDirectory(directory);
    File.saveBytes(path, getBytes());
    #else
    throw 'Copying textures isn\'t supported on this platform.';
    #end
  }

  static function readBytes(path:String):Bytes
  {
    #if sys
    return File.getBytes(path);
    #else
    throw 'Reading files isn\'t supported on this platform.';
    #end
  }

  /**
   * Open a character file, and start placing it.
   */
  public static function openCharacterFile(state:AssetEditorState):Void
  {
    FileUtil.browseForFile('Open Character', [FileUtil.FILE_FILTER_FNFCHAR, FileUtil.FILE_FILTER_JSON], function(file)
    {
      var path:Null<String> = file.fullPath;
      if (path != null) openCharacter(state, Path.normalize(path));
    });
  }

  static function openCharacter(state:AssetEditorState, path:String, rememberPath:Bool = true):Void
  {
    var jsonPath:String = path;
    try
    {
      jsonPath = unpackArchive(path, Constants.EXT_CHARACTER);
    }
    catch (e:Dynamic)
    {
      notify(state, 'Couldn\'t Open Character', 'Failed to read "$path": $e', Error);
      return;
    }

    var charId:String = Path.withoutExtension(Path.withoutDirectory(jsonPath));
    @:privateAccess
    var exists:Bool = CharacterRegistry.characterCache.exists(charId);

    var data:Null<CharacterData> = null;
    var texture:Null<AssetEditorCharacterTexture> = null;
    var extraTextures:Map<String, AssetEditorCharacterTexture> = [];
    try
    {
      data = AssetEditorCharacterDataHandler.parseCharacterData(FileUtil.readStringFromPath(jsonPath), charId);
      if (data == null) throw 'The file isn\'t valid character data.';

      // Textures are looked for beside the JSON.
      // Without them, a file opened over an existing character uses that character's textures.
      var folder:String = Path.directory(jsonPath);
      try
      {
        texture = loadTextureBeside(folder, data.assetPath ?? '');
        if (texture != null && data.assetPath != null) state.openedTextureAssetPaths.set(texture.path, data.assetPath);
      }
      catch (e:Dynamic)
      {
        if (!exists) throw e;
      }
      for (anim in (texture != null ? data.animations : null) ?? [])
      {
        var animPath:Null<String> = anim.assetPath;
        if (animPath == null || animPath == data.assetPath) continue;
        var extra:Null<AssetEditorCharacterTexture> = extraTextures.get(animPath);
        if (extra == null)
        {
          if (findCharacterTextureBeside(folder, animPath) != null)
          {
            extra = loadTextureBeside(folder, animPath);
            state.openedTextureAssetPaths.set(extra.path, animPath);
          }
          else
          {
            extra = loadGameTexture(animPath, data.variation?.parent ?? charId, AssetEditorCharacterDataHandler.isAtlasAnimation(data, anim));
          }
          extraTextures.set(animPath, extra);
        }
        // Saving finds an animation's texture by this path.
        anim.assetPath = extra.path;
      }
    }
    catch (e:Dynamic)
    {
      notify(state, 'Couldn\'t Open Character', 'Failed to open "$path": $e', Error);
      return;
    }

    var opened:Null<CharacterData> = data;
    if (opened == null) return;
    var extras:Array<AssetEditorCharacterTexture> = [for (extra in extraTextures) extra];
    var openedTexture:Null<AssetEditorCharacterTexture> = texture;

    if (!exists)
    {
      if (openedTexture == null) return;
      var created:AssetEditorCharacterTexture = openedTexture;
      state.onCharacterCreated(charId, opened, created, extras);
      if (rememberPath) markCharacterOpened(state, charId, path);
      return;
    }

    Dialogs.messageBox('Replace "$charId" with the opened file?\n\nThis action is destructive. The undo history will be cleared, and opening the file can\'t be undone.',
      'Open Character', MessageBoxType.TYPE_YESNO, true, function(button:DialogButton)
      {
        if (button != DialogButton.YES || state.criticalFailure) return;
        AssetEditorCharacterDataHandler.replaceCharacterData(state, charId, opened, openedTexture, extras);
        if (rememberPath) markCharacterOpened(state, charId, path);
        state.beginCharacterPlacement(charId);
      });
  }

  static function markCharacterOpened(state:AssetEditorState, charId:String, path:String):Void
  {
    state.characterSavePaths.set(charId, path);
    AssetEditorCharacterDataHandler.markCharacterSaved(state, charId);
  }

  /**
   * Load a texture saved beside a JSON.
   */
  static function loadTextureBeside(folder:String, assetPath:String):AssetEditorCharacterTexture
  {
    var path:Null<String> = findCharacterTextureBeside(folder, assetPath);
    if (path == null) throw 'Couldn\'t find a texture atlas folder or spritesheet for "$assetPath".';
    var result = AssetEditorCharacterTexture.load(path);
    var texture:Null<AssetEditorCharacterTexture> = result.texture;
    if (texture == null) throw 'Couldn\'t load the texture "$assetPath": ${result.error ?? 'unknown error'}';
    return texture;
  }

  /**
   * Load a texture from the game's assets.
   * @param ownerId The character whose folder the asset path is relative to.
   */
  public static function loadGameTexture(assetPath:String, ownerId:String, isAtlas:Bool):AssetEditorCharacterTexture
  {
    var folder:String = makeTempFolder('game');
    return loadTextureBeside(folder, copyGameTexture(assetPath, 'gameplay/characters/$ownerId', isAtlas ? 'animateatlas' : 'sparrow', folder));
  }

  /**
   * Find a texture saved beside a JSON, either as a folder or a spritesheet XML.
   * @return The texture atlas folder or spritesheet XML, or `null` if neither is there.
   */
  static function findCharacterTextureBeside(folder:String, assetPath:String):Null<String>
  {
    #if sys
    for (path in [Path.join([folder, assetPath]), Path.join([folder, Path.withoutDirectory(assetPath)])])
    {
      if (FileSystem.exists(path) && FileSystem.isDirectory(path)) return path;
      if (FileSystem.exists('$path.xml')) return '$path.xml';
    }
    #end
    return null;
  }

  /**
   * The path of a prop's texture beside the stage's JSON, or `null` if it isn't there.
   */
  static function getKeptAssetPath(state:AssetEditorState, texture:AssetEditorCharacterTexture, folder:String):Null<String>
  {
    var original:Null<String> = state.openedTextureAssetPaths.get(texture.path);
    if (original == null) return null;
    var textureFolder:String = Path.directory(Path.removeTrailingSlashes(texture.path));
    return Path.normalize(textureFolder) == Path.normalize(folder) ? original : null;
  }

  /**
   * Open a stage file. Props use the textures beside it, or else the game's assets.
   */
  public static function openStageFile(state:AssetEditorState):Void
  {
    FileUtil.browseForFile('Open Stage', [FileUtil.FILE_FILTER_FNFS, FileUtil.FILE_FILTER_JSON], function(file)
    {
      var path:Null<String> = file.fullPath;
      if (path != null) openStage(state, Path.normalize(path));
    });
  }

  static function openStage(state:AssetEditorState, path:String, rememberPath:Bool = true):Void
  {
    var jsonPath:String = path;
    var data:Null<StageData> = null;
    try
    {
      jsonPath = unpackArchive(path, Constants.EXT_STAGE);
      data = StageRegistry.instance.parseEntryDataRaw(FileUtil.readStringFromPath(jsonPath), Path.withoutDirectory(jsonPath));
    }
    catch (e:Dynamic)
    {
      notify(state, 'Couldn\'t Open Stage', 'Failed to read "$path": $e', Error);
      return;
    }
    if (data == null)
    {
      notify(state, 'Couldn\'t Open Stage', 'The file isn\'t valid stage data.', Error);
      return;
    }

    var stageId:String = Path.withoutExtension(Path.withoutDirectory(jsonPath));
    var folder:String = Path.directory(jsonPath);
    for (prop in data.props)
    {
      var beside:Null<String> = findTextureBeside(folder, prop);
      if (beside == null) continue;
      state.openedTextureAssetPaths.set(Path.normalize(beside), prop.assetPath);
      prop.assetPath = beside;
    }

    if (rememberPath)
    {
      state.stageSavePaths.set(stageId, path);
      addRecentStageFile(state, path);
    }
    AssetEditorStageHandler.openStageData(state, stageId, data);
  }

  /**
   * The full path of a prop's texture beside the stage's JSON, or `null` if it isn't there.
   */
  static function findTextureBeside(folder:String, prop:StageDataProp):Null<String>
  {
    #if sys
    if (prop.assetPath.startsWith('#') || Path.isAbsolute(prop.assetPath)) return null;
    var isAnimated:Bool = (prop.animations ?? []).length > 0;
    var kind:String = isAnimated ? (prop.animType ?? 'sparrow').toLowerCase() : 'image';
    for (path in [Path.join([folder, prop.assetPath]), Path.join([folder, Path.withoutDirectory(prop.assetPath)])])
    {
      var found:Bool = switch (kind)
      {
        case 'animateatlas': FileSystem.exists(Path.join([path, 'Animation.json']));
        case 'sparrow': FileSystem.exists('$path.png') && FileSystem.exists('$path.xml');
        case 'image': FileSystem.exists('$path.png');
        default: false;
      };
      if (found) return path;
    }
    return null;
    #else
    return null;
    #end
  }

  /**
   * Set the margin and animation of notifications.
   */
  public static function setupNotifications(state:AssetEditorState):Void
  {
    @:privateAccess
    NotificationManager.GUTTER_SIZE = 10;
    NotificationManager.instance.animationFn = funkin.ui.debug.cameraeditor.handlers.CameraEditorNotificationHandler.AnimateFromBottom;
  }

  /**
   * Show a notification.
   */
  public static function notify(state:AssetEditorState, title:String, body:String, type:NotificationType, ?actions:Array<NotificationActionData>):Void
  {
    NotificationManager.instance.addNotification({
      title: title,
      body: body,
      type: type,
      expiryMs: Constants.NOTIFICATION_DISMISS_TIME,
      actions: actions
    });
  }

  // ==============================
  // BACKUPS
  // ==============================

  /**
   * Where auto-saves and crash backups go. Each save is a folder of its own, named by when it was made.
   */
  public static final BACKUPS_PATH:String = './backups/asset-editor/';

  /**
   * Write every object with unsaved changes into a new backup folder, without changing where they're saved.
   * @return The files written.
   */
  public static function writeBackups(state:AssetEditorState):Array<String>
  {
    var written:Array<String> = [];
    #if sys
    var charIds:Array<String> = [];
    for (map in [state.characterBaselineJson.keys(), state.createdCharacterTextures.keys(), state.createdVariations.keys()])
    {
      for (charId in map)
      {
        if (!charIds.contains(charId) && AssetEditorCharacterDataHandler.hasUnsavedChanges(state, charId)) charIds.push(charId);
      }
    }
    var stageIds:Array<String> = [for (stageId in state.stageDataBackups.keys()) stageId];
    if (charIds.length == 0 && stageIds.length == 0) return written;

    var folder:String = Path.join([BACKUPS_PATH, funkin.util.DateUtil.generateTimestamp()]);
    FileUtil.createDirIfNotExists(folder);

    for (charId in charIds)
    {
      var path:String = Path.join([folder, '$charId.${Constants.EXT_CHARACTER}']);
      try
      {
        writeArchive(path, charId, jsonPath -> writeCharacterJson(state, charId, jsonPath));
        written.push(path);
      }
      catch (e:Dynamic)
      {
        trace('Failed to back up the character "$charId": $e');
      }
    }
    for (stageId in stageIds)
    {
      var path:String = Path.join([folder, '$stageId.${Constants.EXT_STAGE}']);
      try
      {
        writeArchive(path, stageId, jsonPath -> writeStageJson(state, stageId, jsonPath));
        written.push(path);
      }
      catch (e:Dynamic)
      {
        trace('Failed to back up the stage "$stageId": $e');
      }
    }
    #end
    return written;
  }

  /**
   * The newest backup folder, or `null` if there are none.
   */
  public static function getLatestBackupFolder():Null<String>
  {
    #if sys
    if (!FileSystem.exists(BACKUPS_PATH)) return null;
    var folders:Array<String> = [
      for (name in FileSystem.readDirectory(BACKUPS_PATH))
        if (FileSystem.isDirectory(Path.join([BACKUPS_PATH, name])) && getBackupFiles(Path.join([BACKUPS_PATH, name])).length > 0) name
    ];
    if (folders.length == 0) return null;
    // Folder names are timestamps, so the newest sorts last.
    folders.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    return Path.join([BACKUPS_PATH, folders[folders.length - 1]]);
    #else
    return null;
    #end
  }

  /**
   * The characters and stages in a backup folder.
   */
  public static function getBackupFiles(folder:String):Array<String>
  {
    #if sys
    if (!FileSystem.exists(folder)) return [];
    return [
      for (name in FileSystem.readDirectory(folder))
        if (isArchive(name, Constants.EXT_CHARACTER) || isArchive(name, Constants.EXT_STAGE)) Path.join([folder, name])
    ];
    #else
    return [];
    #end
  }

  /**
   * Open every character and stage in the newest backup folder. They keep no save path, so saving asks where.
   */
  public static function restoreLatestBackup(state:AssetEditorState):Void
  {
    var folder:Null<String> = getLatestBackupFolder();
    if (folder == null)
    {
      notify(state, 'No Backups', 'There are no backups to restore.', Warning);
      return;
    }
    for (path in getBackupFiles(folder)) openFile(state, path, false);
  }

  /**
   * Open the backups folder in the file browser.
   */
  public static function openBackupsFolder(state:AssetEditorState):Void
  {
    #if sys
    FileUtil.createDirIfNotExists(BACKUPS_PATH);
    FileUtil.openFolder(Path.join([Sys.getCwd(), BACKUPS_PATH]));
    #end
  }
}
#end
