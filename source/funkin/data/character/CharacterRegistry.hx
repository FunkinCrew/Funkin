package funkin.data.character;

import funkin.assets.Paths;
import funkin.assets.Assets;
import funkin.data.BaseRegistry;
import funkin.data.BaseRegistry.LoadEntriesResult;
import funkin.data.DefaultRegistryImpl;
import funkin.data.character.CharacterData;
import funkin.data.character.CharacterData.CharacterRenderType;
import funkin.data.character.CharacterData.CharacterVariationData;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import flixel.graphics.frames.FlxFrame;
import funkin.play.character.AnimateAtlasCharacter;
import funkin.play.character.BaseCharacter;
import funkin.play.character.SparrowCharacter;
import funkin.play.character.MultiSparrowCharacter;
import funkin.play.character.MultiAnimateAtlasCharacter;
import funkin.play.character.PackerCharacter;
import funkin.util.tasks.TaskHandler;
import funkin.util.tasks.TaskHandler.Task;
import funkin.util.tools.ISingleton;
import lime.app.Promise;
#if FEATURE_MULTITHREADING
import hx.concurrent.collection.SynchronizedArray;
import hx.concurrent.collection.SynchronizedMap;
#end

@:nullSafety
class CharacterRegistry extends BaseRegistry<BaseCharacter, CharacterData, CharacterEntryParams> implements ISingleton implements DefaultRegistryImpl
{
  /**
   * The current version string for the character data format.
   * Handle breaking changes by incrementing this value
   * and adding migration to the `migrateCharacterData()` function.
   */
  public static final CHARACTER_DATA_VERSION:thx.semver.Version = '1.0.3';

  public static final CHARACTER_DATA_VERSION_RULE:thx.semver.VersionRule = '1.0.x';
  #if FEATURE_MULTITHREADING
  static final characterCache:SynchronizedMap<String, CharacterData> = SynchronizedMap.newStringMap();
  #else
  static final characterCache:Map<String, CharacterData> = [];
  #end
  #if FEATURE_MULTITHREADING
  static final characterScriptedClass:SynchronizedMap<String, String> = SynchronizedMap.newStringMap();
  #else
  static final characterScriptedClass:Map<String, String> = [];
  #end

  final variationChildrenByBase:Map<String, Array<CharacterVariation>> = new Map<String, Array<CharacterVariation>>();
  final variationParentById:Map<String, String> = new Map<String, String>();
  final variationById:Map<String, CharacterVariation> = new Map<String, CharacterVariation>();

  static final DEFAULT_CHAR_ID:String = 'UNKNOWN';

  public function new()
  {
    super({
      registryId: 'CHARACTER',
      dataFilePath: 'gameplay/characters/',
      nestedEntries: true,
      versionRule: CHARACTER_DATA_VERSION_RULE
    });
  }

  /**
   * Retrieve a list of all the asset paths required to load the character.
   *
   * @param type The type of asset to query
   * @param entryId The ID of the character to check.
   * @return An array of asset paths, or empty if no assets of that type are required.
   */
  public function queryAssets(type:AssetType, entryId:String, ?params:CharacterEntryParams):Array<AssetPath>
  {
    if (entryId == null || entryId.trim() == '') return [];

    // This is 2026, character scripts can have static functions now.

    var charData:Null<CharacterData> = fetchCharacterData(entryId);
    if (charData == null)
    {
      trace('Failed to query character assets, data not found for "${entryId}"');
      return [];
    }

    var renderType:Null<String> = charData.renderType;
    var charScriptClass:Null<String> = characterScriptedClass.get(entryId);

    if (charScriptClass != null)
    {
      switch (renderType)
      {
        case CharacterRenderType.AnimateAtlas:
          if (AnimateAtlasCharacter.scriptStaticHas(charScriptClass, 'queryAssets'))
          {
            var result:Null<Array<funkin.assets.AssetPath>> = AnimateAtlasCharacter.scriptStaticCall(charScriptClass, 'queryAssets', [type, entryId]);
            if (result != null) return result;
          }
        case CharacterRenderType.MultiSparrow:
          if (MultiSparrowCharacter.scriptStaticHas(charScriptClass, 'queryAssets'))
          {
            var result:Null<Array<funkin.assets.AssetPath>> = MultiSparrowCharacter.scriptStaticCall(charScriptClass, 'queryAssets', [type, entryId]);
            if (result != null) return result;
          }
        case CharacterRenderType.Sparrow:
          if (SparrowCharacter.scriptStaticHas(charScriptClass, 'queryAssets'))
          {
            var result:Null<Array<funkin.assets.AssetPath>> = SparrowCharacter.scriptStaticCall(charScriptClass, 'queryAssets', [type, entryId]);
            if (result != null) return result;
          }
        case CharacterRenderType.Packer:
          if (PackerCharacter.scriptStaticHas(charScriptClass, 'queryAssets'))
          {
            var result:Null<Array<funkin.assets.AssetPath>> = PackerCharacter.scriptStaticCall(charScriptClass, 'queryAssets', [type, entryId]);
            if (result != null) return result;
          }
        case CharacterRenderType.MultiAnimateAtlas:
          if (MultiAnimateAtlasCharacter.scriptStaticHas(charScriptClass, 'queryAssets'))
          {
            var result:Null<Array<funkin.assets.AssetPath>> = MultiAnimateAtlasCharacter.scriptStaticCall(charScriptClass, 'queryAssets', [type, entryId]);
            if (result != null) return result;
          }
        default:
          if (BaseCharacter.scriptStaticHas(charScriptClass, 'queryAssets'))
          {
            var result:Null<Array<funkin.assets.AssetPath>> = BaseCharacter.scriptStaticCall(charScriptClass, 'queryAssets', [type, entryId]);
            if (result != null) return result;
          }
      }
    }

    // Else, use the default function to query assets.

    switch (renderType)
    {
      case CharacterRenderType.AnimateAtlas:
        return AnimateAtlasCharacter.queryAssets(type, entryId);
      case CharacterRenderType.MultiSparrow:
        return MultiSparrowCharacter.queryAssets(type, entryId);
      case CharacterRenderType.Sparrow:
        return SparrowCharacter.queryAssets(type, entryId);
      case CharacterRenderType.Packer:
        return PackerCharacter.queryAssets(type, entryId);
      case CharacterRenderType.MultiAnimateAtlas:
        return MultiAnimateAtlasCharacter.queryAssets(type, entryId);
      default:
        return BaseCharacter.queryAssets(type, entryId);
    }
  }

  /**
   * Returns the idle frame of a character.
   * TODO: Too similar to the other function in PixellatedIcon and really needs a damn rewrite.
   */
  static var pixelIconCache:Map<String, Null<FlxFrame>> = new Map<String, Null<FlxFrame>>();

  /**
   * Cached version of `findCharPixelIconAsset`.
   */
  public static function getCharPixelIconAsset(char:String):Null<FlxFrame>
  {
    if (pixelIconCache.exists(char))
    {
      var cached:Null<FlxFrame> = pixelIconCache.get(char);
      if (cached == null || (cached.parent != null && funkin.assets.FunkinBitmapFrontend.instance.isValid(cached.parent))) return cached;
    }
    var frame:Null<FlxFrame> = findCharPixelIconAsset(char);
    pixelIconCache.set(char, frame);
    return frame;
  }

  static function findCharPixelIconAsset(char:String):Null<FlxFrame>
  {
    var charPath:String = 'ui/freeplay/characters/';

    var charIDParts:Array<String> = char.split('-');
    var iconName:String = '';
    var lastValidIconName:String = '';
    for (i in 0...charIDParts.length)
    {
      iconName += charIDParts[i];

      if (Paths.image(charPath + '${iconName}', false).exists())
      {
        lastValidIconName = iconName;
      }

      if (i < charIDParts.length - 1) iconName += '-';
    }

    charPath += '${lastValidIconName}';

    var assetPath:AssetPath = Paths.image(charPath, false);

    if (!assetPath.exists())
    {
      trace(' WARNING '.warning() + ' Character ${char} has no freeplay icon.');
      return null;
    }

    var isAnimated = assetPath.withAssetType(XML).exists();

    if (isAnimated)
    {
      var frames = Assets.getSparrowAtlas(assetPath);

      var idleFrame:Null<FlxFrame> = frames.frames.find(function(frame:FlxFrame):Bool
      {
        return frame.name.startsWith('idle');
      });

      if (idleFrame == null)
      {
        trace(' WARNING '.warning() + ' Character ${char} has no idle in their freeplay icon.');
        return null;
      }

      return idleFrame;
    }
    else
    {
      var imageFrame = flixel.graphics.frames.FlxImageFrame.fromImage(assetPath.toFlxGraphicAsset());
      return imageFrame.frame;
    }
  }

  /**
   * Builds the variation lookup indexes from explicit CharacterData declarations.
   * Public so editors can call it after adding, removing or changing characters in the cache.
   */
  public function rebuildCharacterVariations():Void
  {
    variationChildrenByBase.clear();
    variationParentById.clear();
    variationById.clear();

    var characterIds:Array<String> = characterCache.keys().array();
    characterIds.sort(Reflect.compare);

    var declarations:Map<String, CharacterVariationLink> = new Map<String, CharacterVariationLink>();

    for (characterId in characterIds)
    {
      var characterData:Null<CharacterData> = characterCache.get(characterId);
      if (characterData == null) continue;

      var variationData:Null<CharacterVariationData> = characterData.variation;
      if (variationData == null) continue;

      var parentId:String = variationData.parent.trim();
      if (parentId == '')
      {
        log(' WARN '.warning() + 'Ignoring variation ${characterId}: parent character ID is empty.');
        continue;
      }

      var displayName:String = characterData.name;
      var authoredName:Null<String> = variationData.name;
      if (authoredName != null && authoredName.trim() != '') displayName = authoredName.trim();

      declarations.set(characterId, {
        parentId: parentId,
        name: displayName
      });
    }

    var usedNamesByBase:Map<String, Map<String, Bool>> = new Map<String, Map<String, Bool>>();

    for (variationId in characterIds)
    {
      var declaration:Null<CharacterVariationLink> = declarations.get(variationId);
      if (declaration == null) continue;

      var variationData:Null<CharacterData> = characterCache.get(variationId);
      var baseData:Null<CharacterData> = characterCache.get(declaration.parentId);
      if (variationData == null) continue;
      if (baseData == null)
      {
        log(' WARN '.warning() + 'Ignoring variation ${variationId}: parent character ${declaration.parentId} does not exist.');
        continue;
      }
      if (declaration.parentId == variationId)
      {
        log(' WARN '.warning() + 'Ignoring variation ${variationId}: a character cannot be its own parent.');
        continue;
      }
      if (declarations.exists(declaration.parentId))
      {
        log(' WARN '.warning() + 'Ignoring nested variation ${variationId}: parent ${declaration.parentId} is also a variation.');
        continue;
      }

      var displayName:String = declaration.name.trim();
      if (displayName == '') displayName = variationData.name;
      if (displayName.trim() == '') displayName = variationId;

      var usedNames:Null<Map<String, Bool>> = usedNamesByBase.get(declaration.parentId);
      if (usedNames == null)
      {
        usedNames = new Map<String, Bool>();
        usedNamesByBase.set(declaration.parentId, usedNames);
      }

      var normalizedName:String = displayName.toLowerCase();
      if (usedNames.exists(normalizedName))
      {
        log(' WARN '.warning() + 'Ignoring variation ${variationId}: ${declaration.parentId} already has a variation named "${displayName}".');
        continue;
      }
      usedNames.set(normalizedName, true);

      var variationEntry:CharacterVariation = {
        id: variationId,
        name: displayName,
        isDefault: false
      };

      variationParentById.set(variationId, declaration.parentId);
      variationById.set(variationId, variationEntry);

      var children:Array<CharacterVariation> = variationChildrenByBase.get(declaration.parentId) ?? [];
      children.push(variationEntry);
      variationChildrenByBase.set(declaration.parentId, children);
    }

    for (baseId in variationChildrenByBase.keys())
    {
      var children:Null<Array<CharacterVariation>> = variationChildrenByBase.get(baseId);
      if (children == null) continue;
      children.sort(function(a:CharacterVariation, b:CharacterVariation):Int
      {
        var nameOrder:Int = Reflect.compare(a.name.toLowerCase(), b.name.toLowerCase());
        return nameOrder != 0 ? nameOrder : Reflect.compare(a.id, b.id);
      });
    }
  }

  /**
   * Returns the base character ID for a character or variation.
   * Returns null when the requested character is not registered.
   */
  public function getBaseCharacterId(charId:String):Null<String>
  {
    if (charId.trim() == '') return null;

    var characterData:Null<CharacterData> = fetchCharacterData(charId);
    if (characterData == null) return null;

    var parentId:Null<String> = variationParentById.get(charId);
    if (parentId != null) return parentId;

    return charId;
  }

  /**
   * Returns the display name for a variation, or null for a base character.
   */
  public function getVariationName(charId:String):Null<String>
  {
    if (charId.trim() == '') return null;

    var variationEntry:Null<CharacterVariation> = variationById.get(charId);
    return variationEntry == null ? null : variationEntry.name;
  }

  /**
   * Returns the selectable variations for a character. The base character is
   * always the first entry and is exposed as the "Default" variation.
   */
  public function getCharacterVariations(charId:String):Array<CharacterVariation>
  {
    var baseId:Null<String> = getBaseCharacterId(charId);
    if (baseId == null) return [];

    var resolvedBaseId:String = baseId;
    var baseData:Null<CharacterData> = fetchCharacterData(resolvedBaseId);
    if (baseData == null) return [];
    if (variationParentById.exists(resolvedBaseId)) return [];

    var result:Array<CharacterVariation> = [];
    var defaultEntry:CharacterVariation = {
      id: resolvedBaseId,
      name: 'Default',
      isDefault: true
    };
    result.push(defaultEntry);

    var variationEntries:Null<Array<CharacterVariation>> = variationChildrenByBase.get(resolvedBaseId);
    if (variationEntries == null) return result;

    for (variationEntry in variationEntries)
    {
      result.push(variationEntry);
    }

    return result;
  }

  /**
   * Lists only base characters, excluding entries registered as variations.
   */
  public function listBaseCharacterIds():Array<String>
  {
    return listEntryIds().filter((charId:String) ->
    {
      var characterData:Null<CharacterData> = fetchCharacterData(charId);
      if (characterData == null) return false;
      return !variationParentById.exists(charId);
    });
  }

  public override function loadEntries():Void
  {
    // Instead of loading the entries, we load the character data.
    pixelIconCache.clear();
    log(' INFO '.info() + 'Parsing all entries...');

    var charIdList:Array<String> = fetchEntryIdsFromFiles();
    log('Fetching data for ${charIdList.length} characters characters...');

    for (charId in charIdList)
    {
      try
      {
        var charData:Null<CharacterData> = parseEntryData(charId);
        if (charData != null)
        {
          log('Loaded character "${charId}"');
          characterCache.set(charId, charData);
        }
      }
      catch (e)
      {
        // Assume error was already logged.
        continue;
      }
    }

    rebuildCharacterVariations();

    var scriptedCharClassNames1:Array<String> = SparrowCharacter.listScriptClasses();
    if (scriptedCharClassNames1.length > 0)
    {
      log('Instantiating ${scriptedCharClassNames1.length} (Sparrow) scripted characters...');
      for (charCls in scriptedCharClassNames1)
      {
        try
        {
          var character:Null<SparrowCharacter> = SparrowCharacter.scriptInit(charCls, DEFAULT_CHAR_ID);
          if (character == null)
          {
            log(' ERROR '.error() + 'Failed to instantiate scripted Sparrow character ($charCls)');
            continue;
          }
          else
          {
            log('Instantiated Sparrow character ($charCls = ${character.characterId})');
            characterScriptedClass.set(character.characterId, charCls);
          }
        }
        catch (e)
        {
          log(' ERROR '.error() + 'Failed to instantiate scripted Sparrow character ($charCls)');
          log(' ERROR '.error() + '$e');
        }
      }
    }
    var scriptedCharClassNames2:Array<String> = PackerCharacter.listScriptClasses();
    if (scriptedCharClassNames2.length > 0)
    {
      log('Instantiating ${scriptedCharClassNames2.length} (Packer) scripted characters...');
      for (charCls in scriptedCharClassNames2)
      {
        try
        {
          var character:Null<PackerCharacter> = PackerCharacter.scriptInit(charCls, DEFAULT_CHAR_ID);
          if (character == null)
          {
            log(' ERROR '.error() + 'Failed to instantiate scripted Packer character ($charCls)');
            continue;
          }
          else
          {
            log('Instantiated Packer character ($charCls = ${character.characterId})');
            characterScriptedClass.set(character.characterId, charCls);
          }
        }
        catch (e)
        {
          log(' ERROR '.error() + 'Failed to instantiate scripted Packer character ($charCls)');
          log(' ERROR '.error() + '$e');
        }
      }
    }
    var scriptedCharClassNames3:Array<String> = MultiSparrowCharacter.listScriptClasses();
    if (scriptedCharClassNames3.length > 0)
    {
      log('Instantiating ${scriptedCharClassNames3.length} (Multi-Sparrow) scripted characters...');
      for (charCls in scriptedCharClassNames3)
      {
        try
        {
          var character:Null<MultiSparrowCharacter> = MultiSparrowCharacter.scriptInit(charCls, DEFAULT_CHAR_ID);
          if (character == null)
          {
            log(' ERROR '.error() + 'Failed to instantiate scripted Multi-Sparrow character ($charCls)');
            continue;
          }
          else
          {
            log('Instantiated Multi-Sparrow character ($charCls = ${character.characterId})');
            characterScriptedClass.set(character.characterId, charCls);
          }
        }
        catch (e)
        {
          log(' ERROR '.error() + 'Failed to instantiate scripted Multi-Sparrow character ($charCls)');
          log(' ERROR '.error() + '$e');
        }
      }
    }
    var scriptedCharClassNames4:Array<String> = AnimateAtlasCharacter.listScriptClasses();
    if (scriptedCharClassNames4.length > 0)
    {
      log('Instantiating ${scriptedCharClassNames4.length} (Animate Atlas) scripted characters...');
      for (charCls in scriptedCharClassNames4)
      {
        try
        {
          var character:Null<AnimateAtlasCharacter> = AnimateAtlasCharacter.scriptInit(charCls, DEFAULT_CHAR_ID);
          if (character == null)
          {
            log(' ERROR '.error() + 'Failed to instantiate scripted character: $charCls');
            continue;
          }
          else
          {
            log('Instantiated Animate Atlas character ($charCls = ${character.characterId})');
            characterScriptedClass.set(character.characterId, charCls);
          }
        }
        catch (e)
        {
          log(' ERROR '.error() + 'Failed to instantiate scripted Animate Atlas character: $charCls');
          log(' ERROR '.error() + '$e');
        }
      }
    }
    var scriptedCharClassNames5:Array<String> = MultiAnimateAtlasCharacter.listScriptClasses();
    if (scriptedCharClassNames5.length > 0)
    {
      log('Instantiating ${scriptedCharClassNames5.length} (Multi-Animate Atlas) scripted characters...');
      for (charCls in scriptedCharClassNames5)
      {
        try
        {
          var character:Null<MultiAnimateAtlasCharacter> = MultiAnimateAtlasCharacter.scriptInit(charCls, DEFAULT_CHAR_ID);
          if (character == null)
          {
            log(' ERROR '.error() + 'Failed to instantiate scripted Multi-Animate Atlas character ($charCls)');
            continue;
          }
          else
          {
            log('Instantiated Multi-Animate Atlas character ($charCls = ${character.characterId})');
            characterScriptedClass.set(character.characterId, charCls);
          }
        }
        catch (e)
        {
          log(' ERROR '.error() + 'Failed to instantiate scripted Multi-Animate Atlas character ($charCls)');
          log(' ERROR '.error() + '$e');
        }
      }
    }
    // NOTE: Only initialize the ones not populated above.
    // BaseCharacter.listScriptClasses() will pick up scripts extending the other classes.
    var scriptedCharClassNames:Array<String> = BaseCharacter.listScriptClasses();

    scriptedCharClassNames = scriptedCharClassNames.filter((charCls:String) ->
    {
      return !(
        scriptedCharClassNames1.contains(charCls)
        || scriptedCharClassNames2.contains(charCls)
        || scriptedCharClassNames3.contains(charCls)
        || scriptedCharClassNames4.contains(charCls)
        || scriptedCharClassNames5.contains(charCls)
      );
    });

    if (scriptedCharClassNames.length > 0)
    {
      log('Instantiating ${scriptedCharClassNames.length} (Base) scripted characters...');
      for (charCls in scriptedCharClassNames)
      {
        var character:Null<BaseCharacter> = BaseCharacter.scriptInit(charCls, DEFAULT_CHAR_ID, Custom);
        if (character == null)
        {
          log(' ERROR '.error() + 'Failed to instantiate scripted character ($charCls)');
          continue;
        }
        else
        {
          log('Instantiated base scripted character ($charCls = ${character.characterId})');
          characterScriptedClass.set(character.characterId, charCls);
        }
      }
    }
    log(' INFO '.info() + 'Successfully instantiated ${characterCache.size()} characters.');
  }

  public override function loadEntriesAsync():lime.app.Future<LoadEntriesResult>
  {
    clearEntries();

    var perf:funkin.util.logging.Perf = new funkin.util.logging.Perf('loadCharacterCacheAsync');
    var promise:lime.app.Promise<LoadEntriesResult> = new lime.app.Promise<LoadEntriesResult>();
    var charIdList:Array<String> = fetchEntryIdsFromFiles();

    #if FEATURE_MULTITHREADING
    var entryDataErrors:SynchronizedArray<
      {entryId:String, error:Any, ?entryCls:String}> = new SynchronizedArray();
    var entryScriptErrors:SynchronizedArray<
      {entryId:String, error:Any, ?entryCls:String}> = new SynchronizedArray();
    var previousScriptedEntryClasses:SynchronizedArray<String> = new SynchronizedArray<String>();
    var scriptedEntryClassNames:SynchronizedArray<String> = new SynchronizedArray<String>();
    #else
    var entryDataErrors:Array<
      {entryId:String, error:Any, ?entryCls:String}> = [];
    var entryScriptErrors:Array<
      {entryId:String, error:Any, ?entryCls:String}> = [];
    var previousScriptedEntryClasses:Array<String> = [];
    var scriptedEntryClassNames:Array<String> = [];
    #end
    var entryCount:Int = 0;
    var completedScriptCount:Int = 0;

    // Used to track the state we're in while loading the characters. This can either be us loading all character data, or loading each scripted character types.
    // For example, `data means we're loading all of the character data currently
    // `packer` means we're currently loading the scripted classes for PackerCharacter, etc.
    var entryLoadingState:String = 'data';

    var loadCharacterDataAsync:Void->Void = () -> {
    }
    var loadScriptedEntriesAsync:Void->Void = () -> {
    }

    var checkAsyncProgress = () ->
    {
      // We're checking the progress on loading the data for all characters.
      if (entryLoadingState == 'data')
      {
        var current:Int = characterCache.size() + entryDataErrors.length;
        if (current == entryCount)
        {
          rebuildCharacterVariations();
          entryCount = 0; // Reset the entry count so it can be used for scripted classes now.
          entryLoadingState = 'sparrow'; // Move to loading scripted characters.
          loadScriptedEntriesAsync();
          log('Finished loading data for characters (1/2)');
        }
      }
      else
      {
        // We're checking the progress on what characters are scripted.
        var current:Int = completedScriptCount;
        if (current == entryCount)
        {
          // We've finished loading the scripted entries for a character type, use a basic state machine switching to the next one.
          switch (entryLoadingState)
          {
            case 'sparrow':
              entryLoadingState = 'packer';
              log('Finished loading scripted sparrow characters (1/6) ($current / ${entryCount})');
            case 'packer':
              entryLoadingState = 'animateatlas';
              log('Finished loading scripted packer characters (2/6) ($current / ${entryCount})');
            case 'animateatlas':
              entryLoadingState = 'multisparrow';
              log('Finished loading scripted animateatlas characters (3/6) ($current / ${entryCount})');
            case 'multisparrow':
              entryLoadingState = 'multianimateatlas';
              log('Finished loading scripted multi-sparrow characters (4/6) ($current / ${entryCount})');
            case 'multianimateatlas':
              entryLoadingState = 'base';
              log('Finished loading scripted multi-animateatlas characters (5/6) ($current / ${entryCount})');
            case 'base':
              log('Finished loading scripted base characters (6/6) ($current / ${entryCount})');
              log('Finished loading all scripted classes for characters (2/2)');

              // NOTE: `entriesFailed` is the sum of errors from loading both scripted classes & data for characters
              // Same for how `entriesLoaded` is the sum successfully loaded entries for character data & scripted classes
              promise.complete({
                entriesLoaded: characterCache.size() + characterScriptedClass.size(),
                entriesFailed: (entryDataErrors.length + entryScriptErrors.length)
              });
              perf.print();
              return;
          }

          // Restart loading scripted entries.
          loadScriptedEntriesAsync();
        }
      }
    }

    var onError:(String,
      {error:Any, entryCls:Null<String>}) -> Void = (entryId, state) ->
      {
        if (entryLoadingState == 'data')
        {
          entryDataErrors.push({
            entryId: entryId,
            error: state.error
          });
        }
        else
        {
          entryScriptErrors.push({
            entryId: entryId,
            error: state.error
          });
          completedScriptCount++;
        }

        // Log based on the current state.
        switch (entryLoadingState)
        {
          case 'data':
            log(' ERROR '.error() + ' Failed to load data for character entry ($entryId)');
          case 'sparrow':
            log(' ERROR '.error() + ' Failed to instantiate scripted Sparrow character ($entryId)');
          case 'packer':
            log(' ERROR '.error() + ' Failed to instantiate scripted Packer character ($entryId)');
          case 'animateatlas':
            log(' ERROR '.error() + ' Failed to instantiate scripted Animate Atlas character ($entryId)');
          case 'multisparrow':
            log(' ERROR '.error() + ' Failed to instantiate scripted Multi-Sparrow character ($entryId)');
          case 'multianimateatlas':
            log(' ERROR '.error() + ' Failed to instantiate scripted Multi-Animate Atlas character ($entryId)');
          case 'base':
            log(' ERROR '.error() + ' Failed to instantiate scripted base character ($entryId)');
        }
        checkAsyncProgress();
      };

    var onUnscriptedEntryLoaded:(String,
      {entryData:CharacterData}) -> Void = (entryId, state) ->
      {
        characterCache.set(entryId, state.entryData);
        log('  Loaded data for character: ${entryId} (${characterCache.size()}+${entryDataErrors.length} / ${charIdList.length})');
        checkAsyncProgress();
      };

    var onScriptedEntryLoaded:(String,
      {entry:BaseCharacter, entryCls:String}) -> Void = (_, state) ->
      {
        var entryId:String = state.entry.characterId;
        if (characterScriptedClass.exists(entryId))
        {
          log(' WARNING '.warning()
            + ' Character "${state.entryCls}" uses an ID that is already in use! ("$entryId") The existing character script will be replaced.');
        }
        characterScriptedClass.set(entryId, state.entryCls);

        log('  Loaded scripted entry: ${entryId} (${state.entryCls}) (${characterScriptedClass.size()}+${entryScriptErrors.length} / ${entryCount})');
        completedScriptCount++;
        checkAsyncProgress();
      };

    var performLoadUnscriptedEntryData:Task = (currentState:State, workOutput:WorkOutput) ->
    {
      var entryId:String = currentState.entryId;
      try
      {
        var charData:Null<CharacterData> = parseEntryData(entryId);
        if (charData != null)
        {
          workOutput.sendComplete({
            entryData: charData
          }, []);
        }
        else
        {
          workOutput.sendError({
            error: 'Failed to load data for character entry (${entryId})'
          });
        }
      }
      catch (e)
      {
        workOutput.sendError({
          entryId: entryId,
          error: e
        });
      }
    }

    var performLoadScriptedEntry:Task = (currentState:State, workOutput:WorkOutput) ->
    {
      var entryCls:String = currentState.entryCls;
      try
      {
        var character:Null<BaseCharacter> = funkin.util.tasks.ScriptLock.run(() -> switch (entryLoadingState)
        {
          case 'sparrow':
            (SparrowCharacter.scriptInit(entryCls, DEFAULT_CHAR_ID) : Null<BaseCharacter>);
          case 'packer':
            PackerCharacter.scriptInit(entryCls, DEFAULT_CHAR_ID);
          case 'animateatlas':
            AnimateAtlasCharacter.scriptInit(entryCls, DEFAULT_CHAR_ID);
          case 'multianimateatlas':
            MultiAnimateAtlasCharacter.scriptInit(entryCls, DEFAULT_CHAR_ID);
          case 'multisparrow':
            MultiSparrowCharacter.scriptInit(entryCls, DEFAULT_CHAR_ID);
          case 'base':
            BaseCharacter.scriptInit(entryCls, DEFAULT_CHAR_ID);
          default:
            null;
        });

        if (character != null)
        {
          workOutput.sendComplete({
            entryCls: entryCls,
            entry: character
          }, []);
        }
        else
        {
          workOutput.sendError({
            entryCls: entryCls,
            error: 'Failed to create scripted entry (${entryCls})'
          });
        }
      }
      catch (e)
      {
        workOutput.sendError({
          entryCls: entryCls,
          error: e,
        });
      }
    }

    loadCharacterDataAsync = () ->
    {
      var loadCharacterDataFuture = TaskHandler.performSimpleTask(() ->
      {
        log('Loading data for ${charIdList.length} characters...');

        entryCount = charIdList.length;

        return true;
      });

      loadCharacterDataFuture.onComplete((_) ->
      {
        for (entryId in charIdList)
        {
          var characterJsonPath = Paths.json('gameplay/characters/${entryId}/${entryId}', false);
          var preloadCharacterDataFuture = Assets.cacheText(characterJsonPath);

          preloadCharacterDataFuture.onError((error) ->
          {
            log(' ERROR '.error() + 'Failed to preload character data for ${entryId}: $error');
            onError(entryId, {
              error: error,
              entryCls: null
            });
          });

          preloadCharacterDataFuture.onComplete((_) ->
          {
            var loadUnscriptedEntryDataFuture = TaskHandler.performTask({
              task: performLoadUnscriptedEntryData,
              initialState: {
                entryId: entryId
              }
            }, new Promise<
              {entryData:CharacterData}>());

            loadUnscriptedEntryDataFuture.onError(onError.bind(entryId));
            loadUnscriptedEntryDataFuture.onComplete(onUnscriptedEntryLoaded.bind(entryId));
          });
        }
      });
    }

    // NOTE: Runs several times as we have to load the scripted classes for multiple different types of characters.
    loadScriptedEntriesAsync = () ->
    {
      var loadScriptedEntriesFuture = TaskHandler.performSimpleTask(() ->
      {
        var scriptedClsNames:Array<String> = switch (entryLoadingState)
        {
          case 'sparrow':
            SparrowCharacter.listScriptClasses();
          case 'packer':
            PackerCharacter.listScriptClasses();
          case 'animateatlas':
            AnimateAtlasCharacter.listScriptClasses();
          case 'multisparrow':
            MultiSparrowCharacter.listScriptClasses();
          case 'multianimateatlas':
            MultiAnimateAtlasCharacter.listScriptClasses();
          case 'base':
            var scriptedClasses:Array<String> = BaseCharacter.listScriptClasses().filter((charCls:String) ->
            {
              // ONLY populate the base character classes that hasn't already been populated.
              return !previousScriptedEntryClasses.contains(charCls);
            });
            scriptedClasses;
          default:
            [];
        }
        scriptedEntryClassNames.clear();

        // We concatenate this list so we can use this when checking for BaseCharacter entries.
        #if FEATURE_MULTITHREADING
        scriptedEntryClassNames.addAll(scriptedClsNames);
        previousScriptedEntryClasses.addAll(scriptedClsNames);
        #else
        scriptedEntryClassNames.append(scriptedClsNames);
        previousScriptedEntryClasses.append(scriptedClsNames);
        #end

        log('Queuing loading for ${scriptedClsNames.length} $entryLoadingState character scripted entries...');
        entryCount += scriptedClsNames.length; // Since this function is called several times, we increment the entry count for each use.

        return true;
      });

      loadScriptedEntriesFuture.onComplete((_) ->
      {
        if (scriptedEntryClassNames.length == 0)
        {
          checkAsyncProgress();
        }
        else
        {
          for (entryCls in scriptedEntryClassNames)
          {
            var loadScriptedEntryFuture = TaskHandler.performTask({
              task: performLoadScriptedEntry,
              initialState: {
                entryCls: entryCls
              }
            }, new Promise<
              {
                entry:BaseCharacter,
                entryCls:String
              }>());
            loadScriptedEntryFuture.onError(onError.bind(entryCls));
            loadScriptedEntryFuture.onComplete(onScriptedEntryLoaded.bind(entryCls));
          }
        }
      });
    }

    // First load the character data for all characters.
    loadCharacterDataAsync();

    return promise.future;
  }

  /**
   * Retrieves a character from the given id and additional parameters.
   * Unlike other registries, this instantiates a new character instead of just re-using an existing entry.
   * @param id The id of the character to fetch.
   * @param params Optional params when loading this character.
   * @return Null<BaseCharacter>
   */
  public override function fetchEntry(id:String, ?params:CharacterEntryParams):Null<BaseCharacter>
  {
    if (id == null || id == '' || !characterCache.exists(id))
    {
      // Gracefully handle songs that don't use this character,
      // or throw an error if the character is missing.

      if (id != null && id != '') trace('Failed to instantiate character, not found in cache: ${id}');
      return null;
    }

    var charData:Null<CharacterData> = characterCache.get(id);
    var charScriptClass:Null<String> = characterScriptedClass.get(id);

    var char:Null<BaseCharacter> = null;

    if (charScriptClass != null)
    {
      if (charData != null)
      {
        switch (charData.renderType)
        {
          case CharacterRenderType.AnimateAtlas:
            char = AnimateAtlasCharacter.scriptInit(charScriptClass, id);
          case CharacterRenderType.MultiSparrow:
            char = MultiSparrowCharacter.scriptInit(charScriptClass, id);
          case CharacterRenderType.Sparrow:
            char = SparrowCharacter.scriptInit(charScriptClass, id);
          case CharacterRenderType.Packer:
            char = PackerCharacter.scriptInit(charScriptClass, id);
          case CharacterRenderType.MultiAnimateAtlas:
            char = MultiAnimateAtlasCharacter.scriptInit(charScriptClass, id);
          default:
            // We're going to assume that the script class does the rendering.
            char = BaseCharacter.scriptInit(charScriptClass, id, {
              renderType: CharacterRenderType.Custom
            });
        }
      }
    }
    else
    {
      if (charData != null)
      {
        switch (charData.renderType)
        {
          case CharacterRenderType.AnimateAtlas:
            char = new AnimateAtlasCharacter(id);
          case CharacterRenderType.MultiSparrow:
            char = new MultiSparrowCharacter(id);
          case CharacterRenderType.Sparrow:
            char = new SparrowCharacter(id);
          case CharacterRenderType.Packer:
            char = new PackerCharacter(id);
          case CharacterRenderType.MultiAnimateAtlas:
            char = new MultiAnimateAtlasCharacter(id);
          default:
            trace(' WARNING '.warning() + ' Instantiating character with undefined renderType ${charData.renderType}');
            char = new BaseCharacter(id, {
              renderType: CharacterRenderType.Custom
            });
        }
      }
    }

    if (char == null)
    {
      trace('Failed to instantiate character: ${id}');
      return null;
    }
    var debug:Bool = params?.debug ?? false;

    trace('Successfully instantiated character (${debug ? 'debug' : 'stable'}): ${id}');

    char.debug = debug;

    // Call onCreate only in the fetchCharacter() function, not at application initialization.
    var event:ScriptEvent = ScriptEvent.get(CREATE);
    ScriptEventDispatcher.callEvent(char, event);
    event.finish();

    return char;
  }

  public override function clearEntries():Void
  {
    pixelIconCache.clear();
    variationChildrenByBase.clear();
    variationParentById.clear();
    variationById.clear();

    if (characterCache != null)
    {
      characterCache.clear();
    }
    if (characterScriptedClass != null)
    {
      characterScriptedClass.clear();
    }
  }

  public override function reloadEntry(id:String):Bool
  {
    pixelIconCache.remove(id);
    characterCache.remove(id);

    try
    {
      var charData:Null<CharacterData> = parseEntryData(id);
      if (charData == null) return false;

      characterCache.set(id, charData);
      return true;
    }
    catch (e)
    {
      return false;
    }
  }

  override function onEntriesReloaded():Void
  {
    rebuildCharacterVariations();
  }

  public override function hasEntry(id:String):Bool
  {
    return characterCache.exists(id);
  }

  public override function countEntries():Int
  {
    return characterCache.size();
  }

  public override function isScriptedEntry(id:String, ?params:CharacterEntryParams):Bool
  {
    return characterScriptedClass.exists(id);
  }

  public override function getScriptedEntryClassName(id:String, ?params:CharacterEntryParams):Null<String>
  {
    return characterScriptedClass.get(id);
  }

  public override function listEntryIds():Array<String>
  {
    return characterCache.keys().array();
  }

  public function parseEntryData(id:String):Null<CharacterData>
  {
    var parser = new json2object.JsonParser<CharacterData>({
      ignoreUnknownVariables: Constants.REGISTRY_IGNORE_UNKNOWN_VARIABLES
    });

    @:privateAccess
    switch (this.loadEntryFile(id))
    {
      case {
        fileName: fileName,
        contents: contents
      }:
        parser.fromJson(funkin.util.SerializerUtil.sanitizeJSON(contents), fileName);
      default:
        return null;
    }

    if (parser.errors.length > 0)
    {
      @:privateAccess
      this.printErrors(parser.errors, id);
      return null;
    }

    // Validate character data after parsing.
    trace(id, parser.value);
    return CharacterData.validateCharacterData(id, parser.value);
  }

  /**
   * Fetches just the character data for a character.
   * @param charId The character ID to fetch.
   * @return The character data, or null if the character was not found.
   */
  public function fetchCharacterData(charId:String):Null<CharacterData>
  {
    if (characterCache.exists(charId)) return characterCache.get(charId);

    return null;
  }

  /**
   * Gets the death music suffix for a character, falling back to its base character
   * when the character is a variation and does not define its own suffix.
   * Sorry not sorry
   */
  public function getDeathMusicSuffix(charId:String):String
  {
    var characterData:Null<CharacterData> = fetchCharacterData(charId);
    var suffix:Null<String> = characterData?.death?.musicSuffix;

    if (suffix == null)
    {
      var baseCharacterId:Null<String> = getBaseCharacterId(charId);
      if (baseCharacterId != null && baseCharacterId != charId)
      {
        suffix = fetchCharacterData(baseCharacterId)?.death?.musicSuffix;
      }
    }

    return suffix ?? '';
  }

  
  /**
   * Gets the blue-ball SFX suffix for a character, falling back to its base character
   * when the character is a variation and does not define its own suffix.
   */
  public function getBlueBallSuffix(charId:String):String
  {
    var characterData:Null<CharacterData> = fetchCharacterData(charId);
    var suffix:Null<String> = characterData?.death?.blueBallSuffix;

    if (suffix == null)
    {
      var baseCharacterId:Null<String> = getBaseCharacterId(charId);
      if (baseCharacterId != null && baseCharacterId != charId)
      {
        suffix = fetchCharacterData(baseCharacterId)?.death?.blueBallSuffix;
      }
    }

    return suffix ?? '';
  }

  /**
   * Gets the pause music suffix for a character, falling back to its base character
   * when the character is a variation and does not define its own suffix.
   */
  public function getPauseMusicSuffix(charId:String):String
  {
    var characterData:Null<CharacterData> = fetchCharacterData(charId);
    var suffix:Null<String> = characterData?.pause?.musicSuffix;

    if (suffix == null)
    {
      var baseCharacterId:Null<String> = getBaseCharacterId(charId);
      if (baseCharacterId != null && baseCharacterId != charId)
      {
        suffix = fetchCharacterData(baseCharacterId)?.pause?.musicSuffix;
      }
    }

    return suffix ?? '';
  }
}

typedef CharacterVariationLink =
{
  var parentId:String;
  var name:String;
}

typedef CharacterVariation =
{
  var id:String;
  var name:String;
  var isDefault:Bool;
}

typedef CharacterEntryParams =
{
  /**
   * Whether this character should be in debug mode when loaded.
   */
  var ?debug:Bool;
}
