package funkin.modding;

import funkin.data.character.CharacterRegistry;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths.AssetPath;
import funkin.data.dialogue.ConversationRegistry;
import funkin.data.dialogue.DialogueBoxRegistry;
import funkin.data.dialogue.SpeakerRegistry;
import funkin.data.event.SongEventRegistry;
import funkin.data.freeplay.album.AlbumRegistry;
import funkin.data.freeplay.player.PlayerRegistry;
import funkin.data.freeplay.style.FreeplayStyleRegistry;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.data.song.SongRegistry;
import funkin.data.stage.StageRegistry;
import funkin.data.stickers.StickerRegistry;
import funkin.data.story.level.LevelRegistry;
import funkin.modding.module.ModuleHandler;
import funkin.play.notes.notekind.NoteKindManager;
import funkin.save.Save;
import funkin.util.FileUtil;
import funkin.util.SortUtil;
import funkin.util.VersionUtil;
import funkin.util.macro.ClassMacro;
import polymod.Polymod;
import polymod.PolymodAssets.PolymodAssetType;
import polymod.PolymodAssets;
import polymod.PolymodConfig;
import polymod.format.ParseRules.TextFileFormat;
import thx.semver.VersionRule;
#if sys
import polymod.fs.ZipFileSystem as PolymodFileSystem;
#else
import polymod.fs.MemoryZipFileSystem as PolymodFileSystem;
#end

/**
 * A class for interacting with Polymod, the atomic modding framework for Haxe.
 */
@:nullSafety
class PolymodHandler
{
  /**
   * The API version for the current version of the game. Since 0.5.0, we've just made this the game version!
   * Minor updates rarely impact mods but major versions sometimes do.
   */
  public static var API_VERSION(get, never):String;

  static function get_API_VERSION():String
  {
    return Constants.VERSION;
  }

  /**
   * The Semantic Versioning rule
   * Indicates which mods are compatible with this version of the game.
   * Using more complex rules allows mods from older compatible versions to stay functioning,
   * while preventing mods made for future versions from being installed.
   */
  public static final API_VERSION_RULE:VersionRule = '>=0.8.0 <0.10.0';

  /**
   * Where relative to the game executable that mods are located.
   */
  public static final MOD_FOLDER:String =
    #if (REDIRECT_ASSETS_FOLDER && mac)
    '../../../../../../../example_mods'
    #elseif REDIRECT_ASSETS_FOLDER
    '../../../../example_mods'
    #else
    'mods'
    #end;

  /**
   * Where relative to the game executable that core assets are located.
   */
  public static final CORE_FOLDER:Null<String> =
    #if (REDIRECT_ASSETS_FOLDER && mac)
    '../../../../../../../assets'
    #elseif REDIRECT_ASSETS_FOLDER
    '../../../../assets'
    #else
    null
    #end;

  /**
   * The path containing the currently enabled mods.
   */
  public static final ENABLED_MODS_PATH:String = '$MOD_FOLDER/enabled.txt';

  /**
   * Populated with the directories of mods once they're successfully loaded.
   */
  public static var loadedModDirs:Array<String> = [];

  /**
   * Populated with the IDs of mods once they're successfully loaded.
   */
  public static var loadedModIds:Array<String> = [];

  // Use SysZipFileSystem on native and MemoryZipFilesystem on web.
  static var modFileSystem:Null<PolymodFileSystem> = null;

  /**
   * If the mods folder doesn't exist, create it.
   */
  public static function createModRoot():Void
  {
    #if FEATURE_POLYMOD_MODS
    FileUtil.createDirIfNotExists(MOD_FOLDER);
    #end
  }

  /**
   * Loads the game with ALL mods enabled with Polymod.
   */
  public static function loadAllMods():Void
  {
    #if sys
    // Create the mod root if it doesn't exist.
    createModRoot();
    #end
    trace('Initializing Polymod (using all mods)...');
    loadModsById(getAllModIds());
  }

  /**
   * Loads the game with configured mods enabled with Polymod.
   */
  public static function loadEnabledMods():Void
  {
    #if sys
    // Create the mod root if it doesn't exist.
    createModRoot();
    #end
    trace('Initializing Polymod (using configured mods)...');
    loadModsById(enabledModIds);
  }

  /**
   * Loads the game without any mods enabled with Polymod.
   */
  public static function loadNoMods():Void
  {
    #if sys
    // Create the mod root if it doesn't exist.
    createModRoot();
    #end
    // We still need to configure the debug print calls etc.
    trace('Initializing Polymod (using no mods)...');
    loadModsById([]);
  }

  /**
   * Load all the mods with the directories they're in.
   * @param modIds The ORDERED list of mod IDs to load.
   */
  public static function loadModsById(modIds:Array<String>):Void
  {
    #if !FEATURE_POLYMOD_MODS
    modIds = [];
    trace('FEATURE_POLYMOD_MODS disabled. skipping mod loading.');
    #end
    buildImports();

    // The scripts that were stopped by an error are gone now, so let the new ones run.
    funkin.modding.ScriptGuard.clear();

    try
    {
      if (modFileSystem == null) modFileSystem = buildFileSystem();
    }
    catch (e:Dynamic)
    {
      trace('Failed to build mod file system: ${Std.string(e)}');
    }

    // Check if the mods to load are actually present before trying to load them.
    var allModIds:Array<String> = getAllModIds();
    var toRemove:Array<String> = [];
    for (modId in modIds)
    {
      if (!allModIds.contains(modId))
      {
        trace('Warning: Mod with ID "${modId}" was configured to be loaded, but was not found in the mods folder!');
        toRemove.push(modId);
      }
    }

    for (modId in toRemove) modIds.remove(modId);

    for (previousModId in loadedModIds)
    {
      if (!modIds.contains(previousModId))
      {
        var previousModAssets = listAllModAssetPaths(previousModId).filter((path) -> isAssetOwnedByMod(previousModId, path));
        funkin.assets.FunkinAssetCache.instance.forceUnloadModAssets(previousModId, previousModAssets);
      }
    }

    var loadedModList:Array<ModMetadata> = polymod.Polymod.init({
      // Root directory for all mods.
      modRoot: MOD_FOLDER,
      // The IDs for one or more mods to load.
      modIds: modIds,
      // Framework being used to load assets.
      framework: OPENFL,
      // The current version of our API.
      apiVersionRule: API_VERSION_RULE,
      // Call this function any time an error occurs.
      errorCallback: PolymodErrorHandler.onPolymodError,
      // Enforce semantic version patterns for each mod.
      // modVersions: null,
      // A map telling Polymod what the asset type is for unfamiliar file extensions.
      // extensionMap: [],

      customFilesystem: modFileSystem,

      frameworkParams: buildFrameworkParams(),

      // List of filenames to ignore in mods. Use the default list to ignore the metadata file, etc.
      ignoredFiles: buildIgnoreList(),

      // Parsing rules for various data formats.
      parseRules: buildParseRules(),

      skipDependencyErrors: true,

      // We plan to parse hxc files LATER!
      useScriptedClasses: false,
      loadScriptsAsync: false
    });

    if (loadedModList == null)
    {
      trace('An error occurred! Failed when loading mods!');
    }
    else
    {
      if (loadedModList.length == 0)
      {
        trace('Mod loading complete. We loaded no mods / ${modIds.length} mods.');
      }
      else
      {
        trace('Mod loading complete. We loaded ${loadedModList.length} / ${modIds.length} mods.');
      }
    }

    loadedModIds = [];
    loadedModDirs = [];
    for (mod in loadedModList)
    {
      trace(' * ${mod.title} v${mod.modVersion} [${mod.id}]');
      loadedModDirs.push(mod.dirName);
      loadedModIds.push(mod.id);
    }

    #if false
    // These log calls can get VERY spammy with a lot of mods, I had just 14 mods installed and it was roughly 8,000 lines of logs.

    var fileList:Array<String> = Polymod.listModFiles(PolymodAssetType.IMAGE);
    trace('Installed mods have replaced ${fileList.length} images.');
    for (item in fileList)
    {
      trace(' * $item');
    }

    fileList = Polymod.listModFiles(PolymodAssetType.TEXT);
    trace('Installed mods have added/replaced ${fileList.length} text files.');
    for (item in fileList)
    {
      trace(' * $item');
    }

    fileList = Polymod.listModFiles(PolymodAssetType.AUDIO_MUSIC);
    trace('Installed mods have replaced ${fileList.length} music files.');
    for (item in fileList)
    {
      trace(' * $item');
    }

    fileList = Polymod.listModFiles(PolymodAssetType.AUDIO_SOUND);
    trace('Installed mods have replaced ${fileList.length} sound files.');
    for (item in fileList)
    {
      trace(' * $item');
    }

    fileList = Polymod.listModFiles(PolymodAssetType.AUDIO_GENERIC);
    trace('Installed mods have replaced ${fileList.length} generic audio files.');
    for (item in fileList)
    {
      trace(' * $item');
    }
    #end
  }

  public static function loadScripts(async:Bool = true):lime.app.Future<
    {success:Int, total:Int}>
  {
    #if FEATURE_CPPIA
    var scriptVersion:String = haxe.macro.Compiler.getDefine('funkin_script');
    var scriptVersionMin:String = haxe.macro.Compiler.getDefine('funkin_script_min');
    var rule:String = '>=$scriptVersionMin <=$scriptVersion';
    trace('Accepting cppia scripts stamped $rule');
    polymod.hscript._internal.PolymodCppiaClassReference.acceptedVersions = rule;
    #elseif (cpp && FEATURE_POLYMOD_MODS)
    // Polymod ignores compiled scripts without saying so when cppia isn't built in, as is the default for debug builds.
    var skipped:Array<String> = Polymod.listModFiles(PolymodAssetType.BYTES).filter((path) -> PolymodConfig.cppiaClassExt.exists((ext) -> path.endsWith(ext)));
    if (skipped.length > 0)
    {
      trace(' WARNING '.warning() + ' Skipping ${skipped.length} compiled script(s), build with -DFEATURE_CPPIA to load them: ${skipped.join(', ')}');
    }
    #end

    funkin.assets.FunkinAssetCache.instance.clearCoreAssetCache();

    if (async)
    {
      return Polymod.registerAllScriptClassesAsync().then((result) ->
      {
        var total = 0;
        var success = 0;

        for (future in result)
        {
          total += 1;
          if (future.isComplete) success += 1;
        }

        return lime.app.Future.withValue({
          success: success,
          total: total
        });
      });
    }
    else
    {
      var result = Polymod.registerAllScriptClasses();

      var total = result.size();
      var success = result.values().filter((v) -> (v == true)).length;
      return lime.app.Future.withValue({
        success: success,
        total: total
      });
    }
  }

  /**
   * Replace the file system used for scanning.
   * NOTE: Won't replace the file system used for actual mods until you rerun `Polymod.init()`.
   *
   * @return polymod.fs.ZipFileSystem or polymod.fs.MemoryZipFileSystem
   */
  static function buildFileSystem():PolymodFileSystem
  {
    polymod.Polymod.onError = PolymodErrorHandler.onPolymodError;
    return new PolymodFileSystem({
      modRoot: MOD_FOLDER,
      autoScan: true
    });
  }

  static function buildImports():Void
  {
    buildConvenienceAliases();
    buildCompatAliases();
    buildBlacklist();
  }

  /**
   * Build Polymod imports and aliases for general convenience.
   */
  static function buildConvenienceAliases():Void
  {
    // Add default imports for common classes.
    final DEFAULT_IMPORTS:Array<Class<Dynamic>> = [
      funkin.Assets,
      funkin.Paths,
      funkin.Preferences,
      funkin.util.Constants,
      flixel.FlxG
    ];

    for (cls in DEFAULT_IMPORTS)
    {
      Polymod.addDefaultImport(cls);
    }
  }

  /**
   * Build Polymod imports and aliases for compatibility with older mods.
   */
  static function buildCompatAliases():Void
  {
    // Older paths for certain classes.
    Polymod.addImportAlias('funkin.data.dialogue.conversation.ConversationRegistry', funkin.data.dialogue.ConversationRegistry);
    Polymod.addImportAlias('funkin.data.dialogue.dialoguebox.DialogueBoxRegistry', funkin.data.dialogue.DialogueBoxRegistry);
    Polymod.addImportAlias('funkin.data.dialogue.speaker.SpeakerRegistry', funkin.data.dialogue.SpeakerRegistry);
    Polymod.addImportAlias('funkin.play.character.CharacterDataParser', funkin.modding.compat.CharacterDataParser);
    Polymod.addImportAlias('funkin.play.character.CharacterData.CharacterDataParser', funkin.data.character.CharacterData);

    Polymod.addImportAlias('funkin.modding.base.ScriptedFunkinSprite', funkin.graphics.FunkinSprite);
    Polymod.addImportAlias('funkin.modding.base.ScriptedMusicBeatState', funkin.ui.MusicBeatState);
    Polymod.addImportAlias('funkin.modding.base.ScriptedMusicBeatSubState', funkin.ui.MusicBeatSubState);

    // TODO: Does this work?
    Polymod.addImportAlias('funkin.graphics.adobeanimate.FlxAtlasSprite', funkin.graphics.FunkinSprite);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxAtlasSprite', funkin.graphics.FunkinSprite);

    Polymod.addImportAlias('funkin.ui.charSelect.CharSelectSubState', funkin.ui.charSelect.CharacterSelectState);
    Polymod.addImportAlias('funkin.ui.charSelect.CharSelectPlayer', funkin.ui.charSelect.characters.CharSelectCharacter);
    Polymod.addImportAlias('funkin.ui.charSelect.CharSelectGF', funkin.ui.charSelect.characters.CharSelectCharacter);
    Polymod.addImportAlias('funkin.ui.charSelect.Lock', funkin.ui.charSelect.icons.Lock);
    Polymod.addImportAlias('funkin.ui.charSelect.Nametag', funkin.ui.charSelect.characters.Nametag);

    Polymod.addImportAlias('funkin.ui.transition.LoadingState', funkin.ui.transition.loading.LoadingState);

    // Sandboxing for compatibility.
    Polymod.addImportAlias('funkin.play.cutscene.VideoCutscene', funkin.modding.compat.VideoCutscene);
    Polymod.addImportAlias('funkin.play.cutscene.CutsceneType', funkin.modding.compat.CutsceneType);
    Polymod.addImportAlias('funkin.play.character.CharacterData.CharacterDataParser', funkin.modding.compat.CharacterDataParser);
    Polymod.addImportAlias('funkin.play.character.CharacterDataParser', funkin.modding.compat.CharacterDataParser);
    Polymod.addImportAlias('funkin.data.character.CharacterDataParser', funkin.modding.compat.CharacterDataParser);
    Polymod.addImportAlias('funkin.FunkinMemory', funkin.memory.FunkinMemory);
    Polymod.addImportAlias('funkin.ui.debug.DebugMenuSubState', funkin.modding.compat.DebugMenuSubState);
    Polymod.addImportAlias('funkin.ui.transition.stickers.StickerSubState', funkin.modding.compat.StickerSubState);
    Polymod.addImportAlias(
      'funkin.ui.transition.stickers.StickerSubState.StickerSubStateParams',
      Type.resolveClass("funkin.modding.compat.StickerSubState.StickerSubStateParams")
    );
    Polymod.addImportAlias(
      'funkin.ui.transition.stickers.StickerSubState.StickerTransitionSprite',
      funkin.modding.compat.StickerSubState.StickerTransitionSprite
    );
    #if html5
    Polymod.addImportAlias('funkin.graphics.video.FunkinVideoSprite', funkin.modding.compat.HTML5Video);
    #end

    // Backwards compatibility for many classes that were removed.
    // These are just wrapper scripted classes that extend the original class.
    Polymod.addImportAlias('funkin.modding.base.ScriptedFunkinSprite', funkin.graphics.FunkinSprite);
    Polymod.addImportAlias('funkin.modding.base.MusicBeatState', funkin.ui.MusicBeatState);
    Polymod.addImportAlias('funkin.modding.base.ScriptedMusicBeatState', funkin.ui.MusicBeatState);
    Polymod.addImportAlias('funkin.modding.base.ScriptedMusicBeatSubState', funkin.ui.MusicBeatSubState);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxBasic', flixel.FlxBasic);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxObject', flixel.FlxObject);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxRuntimeShader', flixel.addons.display.FlxRuntimeShader);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxSprite', flixel.FlxSprite);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxState', flixel.FlxState);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxSubState', flixel.FlxSubState);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxStrip', flixel.FlxStrip);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxTransitionableState', flixel.addons.transition.FlxTransitionableState);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxSpriteGroup', flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxTypedGroup', flixel.group.FlxGroup.FlxTypedGroup);
    Polymod.addImportAlias('funkin.graphics.ScriptedFunkinSprite', funkin.graphics.FunkinSprite);
    Polymod.addImportAlias('funkin.group.ScriptedFunkinGroup', funkin.group.FunkinGroup);
    #if hxvlc
    Polymod.addImportAlias('funkin.graphics.video.ScriptedFunkinVideoSprite', funkin.graphics.video.FunkinVideoSprite);
    #end
    Polymod.addImportAlias('funkin.play.character.ScriptedBaseCharacter', funkin.play.character.BaseCharacter);
    Polymod.addImportAlias('funkin.play.character.ScriptedSparrowCharacter', funkin.play.character.SparrowCharacter);
    Polymod.addImportAlias('funkin.play.character.ScriptedMultiSparrowCharacter', funkin.play.character.MultiSparrowCharacter);
    Polymod.addImportAlias('funkin.play.character.ScriptedMultiAnimateAtlasCharacter', funkin.play.character.MultiAnimateAtlasCharacter);
    Polymod.addImportAlias('funkin.play.character.ScriptedPackerCharacter', funkin.play.character.PackerCharacter);
    Polymod.addImportAlias('funkin.play.character.ScriptedAnimateAtlasCharacter', funkin.play.character.AnimateAtlasCharacter);
    Polymod.addImportAlias('funkin.play.cutscene.dialogue.ScriptedConversation', funkin.play.cutscene.dialogue.Conversation);
    Polymod.addImportAlias('funkin.play.cutscene.dialogue.ScriptedDialogueBox', funkin.play.cutscene.dialogue.DialogueBox);
    Polymod.addImportAlias('funkin.play.cutscene.dialogue.ScriptedSpeaker', funkin.play.cutscene.dialogue.Speaker);
    Polymod.addImportAlias('funkin.play.event.ScriptedSongEvent', funkin.play.event.SongEvent);
    Polymod.addImportAlias('funkin.play.notes.ScriptedStrumline', funkin.play.notes.Strumline);
    Polymod.addImportAlias('funkin.play.notes.notekind.ScriptedNoteKind', funkin.play.notes.notekind.NoteKind);
    Polymod.addImportAlias('funkin.play.notes.notestyle.ScriptedNoteStyle', funkin.play.notes.notestyle.NoteStyle);
    Polymod.addImportAlias('funkin.play.song.ScriptedSong', funkin.play.song.Song);
    Polymod.addImportAlias('funkin.play.stage.ScriptedBopper', funkin.play.stage.Bopper);
    Polymod.addImportAlias('funkin.play.stage.ScriptedStage', funkin.play.stage.Stage);
    Polymod.addImportAlias('funkin.play.stage.ScriptedStageProp', funkin.play.stage.StageProp);
    Polymod.addImportAlias('funkin.ui.ScriptedMusicBeatState', funkin.ui.MusicBeatState);
    Polymod.addImportAlias('funkin.ui.ScriptedMusicBeatSubState', funkin.ui.MusicBeatSubState);
    Polymod.addImportAlias('funkin.ui.freeplay.ScriptedAlbum', funkin.ui.freeplay.Album);
    Polymod.addImportAlias('funkin.ui.freeplay.ScriptedFreeplayStyle', funkin.ui.freeplay.FreeplayStyle);
    Polymod.addImportAlias('funkin.ui.freeplay.backcards.ScriptedBackingCard', funkin.ui.freeplay.backcards.BackingCard);
    Polymod.addImportAlias('funkin.ui.freeplay.charselect.ScriptedPlayableCharacter', funkin.ui.freeplay.charselect.PlayableCharacter);
    Polymod.addImportAlias('funkin.ui.freeplay.dj.ScriptedAnimateAtlasFreeplayDJ', funkin.ui.freeplay.dj.AnimateAtlasFreeplayDJ);
    Polymod.addImportAlias('funkin.ui.freeplay.dj.ScriptedBaseFreeplayDJ', funkin.ui.freeplay.dj.BaseFreeplayDJ);
    Polymod.addImportAlias('funkin.ui.freeplay.dj.ScriptedSparrowFreeplayDJ', funkin.ui.freeplay.dj.SparrowFreeplayDJ);
    Polymod.addImportAlias('funkin.ui.freeplay.dj.ScriptedMultiSparrowFreeplayDJ', funkin.ui.freeplay.dj.MultiSparrowFreeplayDJ);
    Polymod.addImportAlias('funkin.ui.freeplay.dj.ScriptedPackerFreeplayDJ', funkin.ui.freeplay.dj.PackerFreeplayDJ);
    Polymod.addImportAlias('funkin.ui.story.ScriptedLevel', funkin.ui.story.Level);
    Polymod.addImportAlias('funkin.ui.story.ScriptedPanelEntry', funkin.ui.quickpanel.PanelEntry);
    Polymod.addImportAlias('funkin.ui.transition.stickers.ScriptedStickerPack', funkin.ui.transition.stickers.StickerPack);
    Polymod.addImportAlias('funkin.modding.module.ScriptedModule', funkin.modding.module.Module);

    // `FixedBitmapData` was literally just `BitmapData`.
    Polymod.addImportAlias('funkin.graphics.framebuffer.FixedBitmapData', openfl.display.BitmapData);

    // 'ControlsHandler' was moved to the 'funkin.touch.input' package.
    Polymod.addImportAlias('funkin.mobile.input.ControlsHandler', funkin.touch.input.ControlsHandler);

    Polymod.addImportAlias('funkin.mobile.ui.FunkinBackButton', funkin.touch.ui.FunkinBackButton);
    Polymod.addImportAlias('funkin.mobile.ui.FunkinHitbox', funkin.touch.ui.FunkinHitbox);
  }

  /**
   * Build Polymod's blacklist for prohibited classes and packages.
   */
  static function buildBlacklist():Void
  {
    // `lime.utils.Assets` literally just has a private `resolveClass` function for some reason? so we replace it with our own.
    Polymod.addImportAlias('lime.utils.Assets', funkin.Assets);
    Polymod.addImportAlias('openfl.utils.Assets', funkin.Assets);
    Polymod.addImportAlias('openfl.Assets', funkin.Assets);

    // `funkin.util.FileUtil` has unrestricted access to the file system.
    Polymod.addImportAlias('funkin.util.FileUtil', funkin.util.FileUtilSandboxed);

    #if FEATURE_NEWGROUNDS
    // `funkin.api.newgrounds.Leaderboards` allows for submitting cheated scores.
    // We still grant read-only access.
    Polymod.addImportAlias('funkin.api.newgrounds.Leaderboards', funkin.api.newgrounds.Leaderboards.LeaderboardsSandboxed);

    // `funkin.api.newgrounds.Medals` allows for unfair granting of medals.
    // We still grant read-only access.
    Polymod.addImportAlias('funkin.api.newgrounds.Medals', funkin.api.newgrounds.Medals.MedalsSandboxed);

    // `funkin.api.newgrounds.NewgroundsClientSandboxed` allows for submitting cheated data.
    // We still grant read-only access.
    Polymod.addImportAlias('funkin.api.newgrounds.NewgroundsClient', funkin.api.newgrounds.NewgroundsClient.NewgroundsClientSandboxed);
    #end

    Polymod.addImportAlias('funkin.api.discord.DiscordClient', funkin.api.discord.DiscordClient.DiscordClientSandboxed);

    // Add blacklisting for prohibited classes and packages.

    // `polymod.patch.Patches`
    // Stop mods from being able to clear all patches, run arbitrary patches, or register their own declared patches.
    Polymod.blacklistStaticFields(polymod.patch.Patches, [
      'clear',
      'run',
      'registerDeclared',
      'setLoadOrder',
      'unpatchAll'
    ]);

    // `Sys`
    // Sys.command() can run malicious processes
    Polymod.blacklistImport('Sys');

    // `Reflect`
    // Reflect.callMethod() can access blacklisted packages, but some functions are whitelisted
    Polymod.addImportAlias('Reflect', funkin.util.ReflectUtil);

    // `Type`
    // Type.createInstance(Type.resolveClass()) can access blacklisted packages, but some functions are whitelisted
    Polymod.addImportAlias('Type', funkin.util.ReflectUtil);

    // `cpp.Lib`
    // Lib.load() can load malicious DLLs
    Polymod.blacklistImport('cpp.Lib');

    // `sys.Http`
    // Grants access to the network, don't want untrusted mods stealing yo data.
    Polymod.blacklistImport('sys.Http');

    // `haxe.Http`
    // An alias for `sys.Http`, which is also a blacklisted package.
    Polymod.blacklistImport('haxe.Http');

    // `haxe.Unserializer`
    // Unserializer.DEFAULT_RESOLVER.resolveClass() can access blacklisted packages
    Polymod.blacklistImport('haxe.Unserializer');

    // Disable access to all Mobile Utils
    for (cls in ClassMacro.listClassesInPackage('funkin.util.mobile'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    // Disable access to all Extension in the extension package
    for (cls in ClassMacro.listClassesInPackage('extension'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    // `lime.system.CFFI`
    // Can load and execute compiled binaries.
    Polymod.blacklistImport('lime.system.CFFI');

    // `lime.system.JNI`
    // Can load and execute compiled binaries.
    Polymod.blacklistImport('lime.system.JNI');

    // `lime.system.System`
    // System.load() can load malicious DLLs
    Polymod.blacklistImport('lime.system.System');

    // `lime.utils.Assets`
    // Literally just has a private `resolveClass` function for some reason?
    Polymod.blacklistImport('lime.utils.Assets');
    Polymod.blacklistImport('openfl.utils.Assets');
    Polymod.blacklistImport('openfl.Lib');
    Polymod.blacklistImport('openfl.system.ApplicationDomain');
    Polymod.blacklistImport('openfl.net.SharedObject');

    // `openfl.desktop.NativeProcess`
    // Can load native processes on the host operating system.
    Polymod.blacklistImport('openfl.desktop.NativeProcess');

    // `flixel.util.FlxSave`
    // resolveFlixelClasses() can access blacklisted packages
    Polymod.blacklistStaticFields(flixel.util.FlxSave, ['resolveFlixelClasses']);
    // Disallow direct manipulation of save data.
    // openURL skips WindowUtil's URL stripping, scripts must use WindowUtil.openURL
    Polymod.blacklistStaticFields(flixel.FlxG, ['save', 'openURL']);

    /**
     * Using the `AssetManifest` class can get you a `Future` that holds an `AssetLibrary`
     * that you can then use to resolve to blacklisted classes using the `classTypes` field.
    **/
    Polymod.blacklistInstanceFields(lime.utils.AssetLibrary, ['classTypes']);

    // `haxe.Unserializer`
    // Just to be double-sure, lets blacklist some fields of the Unserializer to make it harder to use if you DO get one.
    Polymod.blacklistStaticFields(haxe.Unserializer, ['run']);
    Polymod.blacklistInstanceFields(haxe.Unserializer, ['unserialize']);

    // `haxe.ui`
    // `UIRTTITools.resolveEventClass` allows you to be able to resolve clases from fallback, `bindEvent` uses this.
    Polymod.blacklistImport("haxe.ui.backend.flixel.UIRTTITools");

    // `FileSettingsPersister` can be used to load JSON files from outside of the game.
    Polymod.blacklistImport("haxe.ui.core.FileSettingsPersister");

    // `SettingsManager` can be used to access the serializer & unseralizer, both of which are blacklisted.
    Polymod.blacklistImport("haxe.ui.core.SettingsManager");

    // `FileResourceResolver` allows you to access the content of outside game files.
    Polymod.blacklistImport("haxe.ui.parsers.ui.resolvers.FileResourceResolver");

    // `funkin.save.Save`
    // Direct access to save data is important for scripts (like checking unlocks),
    // but we don't want scripts to be able to perform operations like writing scores.
    Polymod.blacklistInstanceFields(funkin.save.Save, [
      // No direct field access
      'data', // LMFAO definitely not
      'clearData', // No score manipulation please
      'setLevelScore',
      'setSongScore',
      'applySongRank'
    ]);

    // The static side of `Save` can wipe, reload or replace the whole save file.
    Polymod.blacklistStaticFields(funkin.save.Save, [
      'system',
      'load',
      'clearData',
      'saveToNewgrounds',
      'loadFromNewgrounds',
      'debug_queryBadSaveData'
    ]);
    Polymod.blacklistImport('funkin.save.SaveSystem');

    // `flixel.util.FlxSave`
    // A new FlxSave can bind to the game's save file and rewrite it directly.
    // Mods store their own data with `Save.instance.getModOptions()` and `setModOptions()`.
    Polymod.blacklistImport('flixel.util.FlxSave');

    // `funkin.Assets`
    // getLibrary() can use libraries to get blacklisted packages
    Polymod.blacklistStaticFields(funkin.Assets, ['getLibrary']);

    // `openfl.filesystem.FileStream`, `openfl.utils.ByteArray.ByteArrayData`
    // Returns `Unseralizer.run` if encoded in HXSF format, though it does have to be seralized correctly for the exploit to work.
    #if !html5
    Polymod.blacklistInstanceFields(openfl.filesystem.FileStream, ['readObject']);
    #end
    Polymod.blacklistInstanceFields(openfl.utils.ByteArray.ByteArrayData, ['readObject']);

    // `openfl.filesystem.File`
    // Can be used to delete files.
    Polymod.blacklistImport('openfl.filesystem.File');

    // `funkin.api.*`
    // Contains functions which may allow for cheating and such.
    for (cls in ClassMacro.listClassesInPackage('funkin.api'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      if (polymod.hscript._internal.PolymodScriptClass.importOverrides.exists(className)) continue;
      if (polymod.hscript._internal.PolymodScriptClass.importOverrides.values().contains(cls)) continue;
      Polymod.blacklistImport(className);
    }

    // `polymod.*`
    // Contains functions which may allow for un-blacklisting other modules.
    for (cls in ClassMacro.listClassesInPackage('polymod'))
    {
      if (cls == null) continue;
      // Exclude certain allowed classes that mods should have access to.
      if (cls == polymod.Polymod.ModMetadata || cls == polymod.patch.PatchState || cls == polymod.hscript.PolymodScriptBridge) continue;

      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    // `hscript.*
    // Contains functions which may allow for interpreting unsanitized strings.
    for (cls in ClassMacro.listClassesInPackage('hscript'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    // `io.newgrounds.*`
    // Contains functions which allow for cheating medals and leaderboards.
    for (cls in ClassMacro.listClassesInPackage('io.newgrounds'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    // `sys.*`
    // Access to system utilities such as the file system.
    for (cls in ClassMacro.listClassesInPackage('sys'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    // `lime.net.*`
    // Grants access to the network, don't want untrusted mods stealing yo data.
    for (cls in ClassMacro.listClassesInPackage('lime.net'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    #if native
    // `lime._internal.backend.native.NativeHTTPRequest`
    // Grants access to the network, don't want untrusted mods stealing yo data.
    Polymod.blacklistImport("lime._internal.backend.native.NativeHTTPRequest");
    #elseif (js && html5)
    // `lime._internal.backend.html5.HTML5HTTPRequest`
    // Grants access to the network, don't want untrusted mods stealing yo data.
    Polymod.blacklistImport("lime._internal.backend.html5.HTML5HTTPRequest");
    #end

    // `openfl.net.*`
    // Grants access to the network, don't want untrusted mods stealing yo data.
    for (cls in ClassMacro.listClassesInPackage('openfl.net'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    // `funkin.util.macro.*`
    // CompiledClassList's get function allows access to sys and Newgrounds classes
    // None of the classes are suitable for mods anyway
    for (cls in ClassMacro.listClassesInPackage('funkin.util.macro'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    // `funkin.modding.install.*`, `funkin.util.protocol.*`
    // Can download and install mods, queue install links and change the URL scheme registration.
    for (cls in ClassMacro.listClassesInPackage('funkin.modding.install'))
    {
      if (cls == null) continue;
      Polymod.blacklistImport(Type.getClassName(cls));
    }

    for (cls in ClassMacro.listClassesInPackage('funkin.util.protocol'))
    {
      if (cls == null) continue;
      Polymod.blacklistImport(Type.getClassName(cls));
    }

    // Blacklist mod installing from scripts.
    Polymod.blacklistImport('funkin.ui.modmenu.ModMenuInstaller');
    Polymod.blacklistInstanceFields(funkin.ui.modmenu.ModMenuInstaller, ['installDropped', 'beginOneClick']);
    Polymod.blacklistInstanceFields(funkin.ui.modmenu.ModMenuState, ['installer', 'onDropFile', 'beginOneClickInstall']);

    // File loaders that take any path on disk, which lets a script read files outside the game folder.
    final FILE_LOADERS:Array<String> = ['fromFile', 'loadFromFile', 'fromFiles', 'loadFromFiles'];
    Polymod.blacklistStaticFields(lime.graphics.Image, FILE_LOADERS);
    Polymod.blacklistStaticFields(lime.media.AudioBuffer, FILE_LOADERS);
    Polymod.blacklistStaticFields(lime.text.Font, FILE_LOADERS);
    Polymod.blacklistStaticFields(lime.utils.AssetLibrary, FILE_LOADERS);
    Polymod.blacklistStaticFields(lime.utils.AssetManifest, FILE_LOADERS);
    Polymod.blacklistStaticFields(openfl.display.BitmapData, FILE_LOADERS);
    Polymod.blacklistStaticFields(openfl.media.Sound, FILE_LOADERS);
    Polymod.blacklistStaticFields(openfl.text.Font, FILE_LOADERS);
    Polymod.blacklistStaticFields(openfl.utils.AssetLibrary, FILE_LOADERS);

    // `lime.utils.Bytes` and `openfl.utils.ByteArray` are abstracts, so the fields live on their implementation classes.
    for (implName in ['lime.utils._Bytes.Bytes_Impl_', 'openfl.utils._ByteArray.ByteArray_Impl_'])
    {
      var impl:Null<Class<Dynamic>> = Type.resolveClass(implName);
      if (impl != null) Polymod.blacklistStaticFields(impl, FILE_LOADERS);
    }

    // `haxe.ui.loaders.image.*`
    // The http loader fetches any URL and the file loader reads any path.
    Polymod.blacklistImport('haxe.ui.loaders.image.ImageLoader');
    Polymod.blacklistImport('haxe.ui.loaders.image.HttpImageLoader');
    Polymod.blacklistImport('haxe.ui.loaders.image.FileImageLoader');

    #if hxvlc
    // `hxvlc`
    // VLC opens any URL it is handed. Scripts must go through FunkinVideoSprite, which only loads local media.
    Polymod.addImportAlias('hxvlc.flixel.FlxVideoSprite', funkin.graphics.video.FunkinVideoSprite);
    Polymod.blacklistImport('hxvlc.flixel.FlxVideo');
    Polymod.blacklistImport('hxvlc.openfl.Video');
    Polymod.blacklistInstanceFields(hxvlc.openfl.Video, ['load', 'precache', 'loadFromSubItem', 'addSlave']);
    Polymod.blacklistInstanceFields(hxvlc.flixel.FlxVideoSprite, ['loadFromSubItem', 'addSlave']);
    #end

    // External classes for android that bridge to private JNI methods & callbacks
    Polymod.blacklistImport('funkin.external.android.CallbackUtil');
    Polymod.blacklistImport('funkin.external.android.DataFolderUtil');
    Polymod.blacklistImport('funkin.external.android.JNIUtil');

    // Blacklists accessing the interp for polymod hscript
    Polymod.blacklistInstanceFields(polymod.hscript._internal.PolymodScriptClass.PolymodScriptClass, ['_interp']);

    Polymod.blacklistDynamicFieldNames([
      'openURL',
      'registerDeclared',
      'setLoadOrder',
      'unpatchAll',
      'fromFile',
      'loadFromFile',
      'fromFiles',
      'loadFromFiles',
      'loadFromSubItem',
      'addSlave',
      'installDropped',
      'beginOneClick',
      'beginOneClickInstall',
      'resolveFlixelClasses',
      'classTypes',
      'unserialize',
      'getLibrary',
      'readObject',
      'clearData',
      'setLevelScore',
      'setSongScore',
      'applySongRank',
      '_interp'
    ]);
  }

  /**
   * Gets a specific mod's metadata by its ID.
   * @param id The ID to use.
   * @return The retrieved metadata.
   */
  public static function getMetadataByModId(id:String):Null<ModMetadata>
  {
    var allMods:Array<ModMetadata> = getAllMods();
    for (mod in allMods)
    {
      if (mod.id == id)
      {
        return mod;
      }
    }

    return null;
  }

  /**
   * Gets a specific mod's metadata by its directory name.
   * @param dir The directory name to use.
   * @return The retrieved metadata.
   */
  public static function getMetadataByModDir(dir:String):Null<ModMetadata>
  {
    var allMods:Array<ModMetadata> = getAllMods();
    for (mod in allMods)
    {
      if (mod.dirName == dir)
      {
        return mod;
      }
    }

    return null;
  }

  /**
   * Build a list of file paths that will be ignored in mods.
   */
  static function buildIgnoreList():Array<String>
  {
    var result = Polymod.getDefaultIgnoreList();

    result.push('.vscode');
    result.push('.idea');
    result.push('.git');
    result.push('.gitignore');
    result.push('.gitattributes');
    result.push('.jj');
    result.push('.DS_Store');
    result.push('README.md');
    // Sources and build scripts a mod ships for its compiled code. Not assets.
    result.push('cppia-src');
    result.push('build.sh');
    result.push('build.ps1');

    return result;
  }

  static function buildParseRules():polymod.format.ParseRules
  {
    var output:polymod.format.ParseRules = polymod.format.ParseRules.getDefault();
    // Ensure TXT files have merge support.
    output.addType('txt', TextFileFormat.LINES);

    // You can specify the format of a specific file, with file extension.
    // output.addFile("data/introText.txt", TextFileFormat.LINES)
    return output;
  }

  static inline function buildFrameworkParams():polymod.Polymod.FrameworkParams
  {
    return {
      assetLibraryPaths: ['default' => ''],
      coreAssetRedirect: CORE_FOLDER,
    }
  }

  /**
   * Get all installed mods. Incompatible mods are excluded.
   *
   * @param force Force the game to reload the list of mods from the file system.
   * @return An array of mod metadata
   */
  public static function getAllMods(force:Bool = false):Array<ModMetadata>
  {
    return scanMods(false, force);
  }

  /**
   * Get all installed mods including incompatible ones.
   * Used by the Mod Menu.
   *
   * @param force Force the game to reload the list of mods from the file system.
   * @return An array of mod metadata
   */
  public static function getAllModsIncludingIncompatible(force:Bool = false):Array<ModMetadata>
  {
    return scanMods(true, force);
  }

  /**
   * Scan the mods folder. Optionally include incompatible mods.
   *
   * @param includeIncompatible Whether to return mods that don't satisfy `API_VERSION_RULE`.
   * @param force Force the game to reload the list of mods from the file system.
   * @return An array of mod metadata
   */
  static function scanMods(includeIncompatible:Bool, force:Bool):Array<ModMetadata>
  {
    #if !FEATURE_POLYMOD_MODS
    trace('FEATURE_POLYMOD_MODS disabled. skipping mod scan.');
    return [];
    #end
    trace('Scanning the mods folder...');

    var modMetadata:Array<ModMetadata> = [];
    try
    {
      if (modFileSystem == null #if sys || force #end) modFileSystem = buildFileSystem();

      var scanParams:Dynamic = {
        modRoot: MOD_FOLDER,
        fileSystem: modFileSystem,
        errorCallback: PolymodErrorHandler.onPolymodError
      };
      if (!includeIncompatible) scanParams.apiVersionRule = API_VERSION_RULE;
      modMetadata = Polymod.scan(scanParams);
    }
    catch (e:Dynamic)
    {
      trace('Error scanning mods folder: ${Std.string(e)}');
      return [];
    }
    trace('Found ${modMetadata.length} mods when scanning.');
    return modMetadata;
  }

  /**
   * Check if a mod is compatible with the current API version.
   *
   * @param mod The mod metadata to check.
   * @return Whether the mod satisfies `API_VERSION_RULE`.
   */
  public static function isModCompatible(mod:ModMetadata):Bool
  {
    if (mod == null) return true;
    return mod.isCompatible(API_VERSION_RULE);
  }

  /**
   * Retrieve a list of ALL mod IDs, including disabled mods.
   * @return An array of mod IDs
   */
  public static function getAllModIds():Array<String>
  {
    var modIds:Array<String> = [for (i in getAllMods()) i.id];
    return modIds;
  }

  /**
   * Retrieve a list of ALL mod directory names, including disabled mods.
   * @return An array of mod direcotry names
   */
  public static function getAllModDirs():Array<String>
  {
    var modDirs:Array<String> = [for (i in getAllMods()) i.dirName];
    return modDirs;
  }

  /**
   * Enable a mod by its ID.
   * @param modId The ID of the mod to enable, which can be found in the mod's metadata.
   */
  public static function enableMod(modId:String):Void
  {
    #if FEATURE_POLYMOD_MODS
    var enabledModIds:Array<String> = PolymodHandler.enabledModIds;
    if (!enabledModIds.contains(modId))
    {
      enabledModIds.push(modId);
      PolymodHandler.enabledModIds = enabledModIds;
    }
    #end
  }

  /**
   * Disable a mod by its ID.
   * @param modId The ID of the mod to disable, which can be found in the mod's metadata.
   */
  public static function disableMod(modId:String):Void
  {
    #if FEATURE_POLYMOD_MODS
    var enabledModIds:Array<String> = PolymodHandler.enabledModIds;
    if (enabledModIds.contains(modId))
    {
      enabledModIds.remove(modId);
      PolymodHandler.enabledModIds = enabledModIds;
    }
    #end
  }

  public static function disableAllMods():Void
  {
    PolymodHandler.enabledModIds = [];
  }

  /**
   * Retrieve a list of metadata for all enabled mods.
   * @return An array of mod metadata, in mod load order.
   */
  public static function getEnabledMods():Array<ModMetadata>
  {
    var enabledModIds:Array<String> = PolymodHandler.enabledModIds;
    var modMetadata:Array<ModMetadata> = getAllMods();
    var enabledMods:Array<ModMetadata> = modMetadata.filter((item) ->
    {
      return enabledModIds.contains(item.id);
    });

    // Sort the mods by the order they are enabled in.
    enabledMods.sort((a, b) ->
    {
      return enabledModIds.indexOf(a.id) - enabledModIds.indexOf(b.id);
    });

    return enabledMods;
  }

  /**
   * Retrieve a list of metadata for all disabled mods.
   * @return An array of mod metadata, in alphabetical order by mod title.
   */
  public static function getDisabledMods():Array<ModMetadata>
  {
    var modMetadata:Array<ModMetadata> = getAllMods();
    var enabledModIds:Array<String> = PolymodHandler.enabledModIds;
    var disabledMods:Array<ModMetadata> = modMetadata.filter((item) ->
    {
      return !enabledModIds.contains(item.id);
    });

    // Sort the mods by alphabetical mod title.
    disabledMods.sort((a, b) ->
    {
      return SortUtil.alphabetically(a.title, b.title);
    });

    return disabledMods;
  }

  /**
   * Get all disabled mods including incompatible ones.
   * Incompatible mods sort to the bottom.
   * @return An array of mod metadata, in alphabetical order by mod title.
   */
  public static function getDisabledModsIncludingIncompatible(force:Bool = false):Array<ModMetadata>
  {
    var modMetadata:Array<ModMetadata> = getAllModsIncludingIncompatible(force);
    var enabledModIds:Array<String> = PolymodHandler.enabledModIds;
    var disabledMods:Array<ModMetadata> = modMetadata.filter((item) ->
    {
      return !enabledModIds.contains(item.id);
    });

    // Sort the mods by alphabetical mod title, pushing incompatible mods to the bottom.
    disabledMods.sort((a, b) ->
    {
      var aCompatible:Bool = isModCompatible(a);
      var bCompatible:Bool = isModCompatible(b);
      if (aCompatible != bCompatible) return aCompatible ? 1 : -1;
      return SortUtil.alphabetically(a.title, b.title);
    });

    return disabledMods;
  }

  /**
   * Clear and reload from disk all data assets, synchronously.
   * Useful for "hot reloading" for fast iteration!
   */
  public static function forceReloadAssets():Void
  {
    // Forcibly clear scripts so that scripts can be edited.
    ModuleHandler.clearModuleCache();
    Polymod.clearScripts();

    // Forcibly reload Polymod so it finds any new files.
    // This will also register all scripts.
    funkin.modding.PolymodHandler.loadEnabledMods();

    // Reload everything that is cached.
    // Currently this freezes the game for a second but I guess that's tolerable?

    // TODO: Reload event callbacks

    // These MUST be imported at the top of the file and not referred to by fully qualified name,
    // to ensure build macros work properly.
    SongEventRegistry.loadEventCache();

    SongRegistry.instance.loadEntries();
    LevelRegistry.instance.loadEntries();
    NoteStyleRegistry.instance.loadEntries();
    PlayerRegistry.instance.loadEntries();
    ConversationRegistry.instance.loadEntries();
    DialogueBoxRegistry.instance.loadEntries();
    SpeakerRegistry.instance.loadEntries();
    AlbumRegistry.instance.loadEntries();
    StageRegistry.instance.loadEntries();
    StickerRegistry.instance.loadEntries();
    FreeplayStyleRegistry.instance.loadEntries();

    CharacterRegistry.instance.loadEntries();
    NoteKindManager.initialize();
    ModuleHandler.loadModuleCache();
    ModuleHandler.callOnCreate();
  }

  /**
   * The mods currently enabled.
   */
  public static var enabledModIds(get, set):Array<String>;

  static function get_enabledModIds():Array<String>
  {
    #if FEATURE_POLYMOD_MODS
    #if desktop
    if (!FileUtil.fileExists(ENABLED_MODS_PATH)) return [];

    var content:String = FileUtil.readStringFromPath(ENABLED_MODS_PATH).trim();
    if (content.length == 0) return [];

    return[for (line in content.split('\n')) line.trim()].filter(modId -> modId.length > 0);
    #else
    return Save.instance.enabledModIds.value;
    #end
    #else
    return [];
    #end
  }

  static function set_enabledModIds(value:Array<String>):Array<String>
  {
    #if FEATURE_POLYMOD_MODS
    #if desktop
    var content:String = value.join('\n');
    FileUtil.writeStringToPath(ENABLED_MODS_PATH, content, Force);
    #else
    Save.instance.enabledModIds.value = value;
    Save.system.flush();
    #end
    return value;
    #else
    return [];
    #end
  }

  #if (js && FEATURE_POLYMOD_MODS)
  public static function addModByBytes(modPath:String, modBytes:haxe.io.Bytes)
  {
    if (modFileSystem == null)
    {
      modFileSystem = buildFileSystem();
    }

    modFileSystem.addZipFile(modPath, modBytes);
  }

  @:nullSafety(Off)
  public static function loadModFromFileDialog(?onComplete:Void->Void):Void
  {
    var input:js.html.InputElement = cast js.Browser.document.createElement('input');
    input.type = 'file';
    input.accept = (PolymodConfig.archiveModExt ?? ['.zip']).join(',');
    input.multiple = true;
    input.style.display = 'none';
    js.Browser.document.body.appendChild(input);

    input.onchange = function(e)
    {
      var files:Array<js.html.File> = cast input.files;
      if (files.length == 0)
      {
        return;
      }

      var archiveExtensions:Array<String> = [
        for (extension in (PolymodConfig.archiveModExt ?? ['.zip'])) extension
          .toLowerCase()
          .startsWith('.') ? extension.toLowerCase()
          .substr(1) : extension.toLowerCase()
      ];

      var total = 0;
      var loaded = 0;
      var zipData:Array<
        {name:String, bytes:haxe.io.Bytes}> = [];

      for (file in files)
      {
        if (!archiveExtensions.contains(haxe.io.Path.extension(file.name).toLowerCase()))
        {
          continue;
        }

        total++;

        var reader = new js.html.FileReader();
        reader.onload = function(_)
        {
          var arrayBuffer:js.lib.ArrayBuffer = reader.result;
          var bytes = haxe.io.Bytes.ofData(arrayBuffer);
          zipData.push({
            name: file.name,
            bytes: bytes
          });
          loaded++;

          if (loaded == total)
          {
            if (zipData.length == 0)
            {
              return;
            }

            for (item in zipData)
            {
              addModByBytes(item.name, item.bytes);
            }

            if (onComplete != null) onComplete();
          }
        };

        reader.onerror = function(_)
        {
          trace('Error reading file: ' + file.name);
          loaded++;
        };

        reader.readAsArrayBuffer(file);
      }

      if (total == 0)
      {
        return;
      }
    };

    input.click();
  }
  #end

  public static function readModDirectory():Array<String>
  {
    #if sys
    var newItems = [];
    try
    {
      newItems = FileUtil.readDir(MOD_FOLDER);
    }
    catch (e:Dynamic)
    {
      trace(' MOD MENU '.bold().bg_orange() + ' Failed to read mods folder: ${Std.string(e)}');
      return [];
    }
    return newItems;
    #else
    return getAllModIds();
    #end
  }

  static final PERSIST_ALL_ASSETS_VERSION_RULE:thx.semver.VersionRule = '<0.9.x';

  static function isAssetOwnedByMod(modId:String, assetPath:String):Bool
  {
    #if FEATURE_POLYMOD_MODS
    final modIndex = loadedModIds.indexOf(modId);
    if (modIndex < 0 || modIndex >= loadedModDirs.length) return false;

    final modDir = loadedModDirs[modIndex];
    if (modDir == null || modDir.length == 0) return false;

    final resolvedPath = PolymodAssets.getPath(assetPath);
    if (resolvedPath == null || resolvedPath.length == 0) return false;

    final normalizedModDir = modDir.replace('\\', '/');
    final normalizedResolvedPath = resolvedPath.replace('\\', '/');

    return normalizedResolvedPath == normalizedModDir || StringTools.startsWith(normalizedResolvedPath, normalizedModDir + '/');
    #else
    return false;
    #end
  }

  /**
   * List every asset path that a specific mod provides.
   */
  static function listAllModAssetPaths(modId:String):Array<String>
  {
    final result:Array<String> = [];

    #if FEATURE_POLYMOD_MODS
    @:privateAccess
    {
      result.append(PolymodAssets.listInMod(modId, BYTES));
      result.append(PolymodAssets.listInMod(modId, IMAGE));
      result.append(PolymodAssets.listInMod(modId, AUDIO_GENERIC));
      result.append(PolymodAssets.listInMod(modId, AUDIO_MUSIC));
      result.append(PolymodAssets.listInMod(modId, AUDIO_SOUND));
      result.append(PolymodAssets.listInMod(modId, VIDEO));
      result.append(PolymodAssets.listInMod(modId, TEXT));
      result.append(PolymodAssets.listInMod(modId, FONT));
      result.append(PolymodAssets.listInMod(modId, UNKNOWN));
    }
    #end

    return result;
  }

  /**
   * Get a list of assets which should be always loaded in cache.
   *
   * @param type The type of assets to load.
   * @return A list of asset paths.
   */
  public static function queryPersistentAssets(type:AssetType):Array<AssetPath>
  {
    #if !html5
    // We don't need this outside HTML5, since desktop/mobile can load assets synchronously.
    return [];
    #else
    if (loadedModIds.length == 0) return [];

    var results:Array<AssetPath> = [];

    var availableMods:Array<ModMetadata> = getAllModsIncludingIncompatible();
    var modMetadatas:Map<String, ModMetadata> = [];
    // This step is kinda dumb.
    for (modId in loadedModIds)
    {
      for (mod in availableMods)
      {
        if (mod.id == modId)
        {
          modMetadatas[modId] = mod;
          break;
        }
      }
    }

    for (modId in loadedModIds)
    {
      var mod = modMetadatas[modId];
      if (mod == null) continue;

      if (!VersionUtil.validateVersionStr(mod.apiVersion, PERSIST_ALL_ASSETS_VERSION_RULE)) continue;

      // If we are here, the mod is older than 0.9.0, so it won't have fully implemented queryAssets() properly.
      // We will need to persistently load all assets from the mod.
      @:privateAccess
      switch (type)
      {
        case IMAGE:
          results.append(PolymodAssets.listInMod(modId, IMAGE).map((path) -> funkin.assets.Paths.raw(path)));
        case SOUND:
          results.append(PolymodAssets.listInMod(modId, AUDIO_GENERIC).map((path) -> funkin.assets.Paths.raw(path)));
          results.append(PolymodAssets.listInMod(modId, AUDIO_SOUND).map((path) -> funkin.assets.Paths.raw(path)));
        case VIDEO:
          results.append(PolymodAssets.listInMod(modId, VIDEO).map((path) -> funkin.assets.Paths.raw(path)));
        case TEXT:
          results.append(PolymodAssets.listInMod(modId, TEXT).map((path) -> funkin.assets.Paths.raw(path)));
        case JSON:
          results.append(PolymodAssets.listInMod(modId, TEXT).map((path) -> funkin.assets.Paths.raw(path)));
        case SHADER:
          results.append(PolymodAssets.listInMod(modId, TEXT).map((path) -> funkin.assets.Paths.raw(path)));
        case SCRIPT:
          results.append(PolymodAssets.listInMod(modId, TEXT).map((path) -> funkin.assets.Paths.raw(path)));
        case SCRIPTED_CLASS:
          results.append(PolymodAssets.listInMod(modId, TEXT).map((path) -> funkin.assets.Paths.raw(path)));
        case XML:
          results.append(PolymodAssets.listInMod(modId, TEXT).map((path) -> funkin.assets.Paths.raw(path)));
        case FONT:
          results.append(PolymodAssets.listInMod(modId, FONT).map((path) -> funkin.assets.Paths.raw(path)));
        default:
          results.append(PolymodAssets.listInMod(modId, UNKNOWN).map((path) -> funkin.assets.Paths.raw(path)));
      }
    }

    return results;
    #end
  }
}
