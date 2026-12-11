package funkin.play.stage;

import openfl.display.BlendMode;
import flixel.util.FlxColor;
import funkin.graphics.FunkinCamera;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxPoint;
import flixel.system.FlxAssets.FlxShader;
import flixel.util.FlxSort;
import openfl.display.BitmapData;
import funkin.modding.IScriptedClass.IPlayStateScriptedClass;
import funkin.modding.events.ScriptEvent;
import funkin.play.PlayState;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.play.character.BaseCharacter;
import funkin.data.IRegistryEntry;
import funkin.data.stage.StageData;
import funkin.data.stage.StageData.StageDataCharacter;
import funkin.data.stage.StageRegistry;
import funkin.util.SortUtil;
import funkin.util.assets.FlxAnimationUtil;
import funkin.graphics.FunkinSprite;
import funkin.group.FunkinGroup;
//
// ~PATHS~
//
import funkin.assets.Assets;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths.AnimateAtlasAssetPathBuilder;
import funkin.assets.Paths.AssetPath;
import funkin.assets.Paths.MusicAssetPathBuilder;
import funkin.assets.ValidatedPaths as Paths;

typedef StagePropGroup = FlxTypedSpriteGroup<StageProp>;

/**
 * A Stage is a group of objects rendered in the PlayState.
 *
 * A Stage is comprised of one or more props, each of which is an FlxSprite.
 */
class Stage extends FlxSpriteGroup implements IPlayStateScriptedClass implements IRegistryEntry<StageData>
{
  public var vcamPoint:Null<FlxPoint> = null;
  public var stageName(get, never):String;

  function get_stageName():String
  {
    return _data?.name ?? 'Unknown';
  }

  public var camZoom(get, never):Float;

  function get_camZoom():Float
  {
    return _data?.cameraZoom ?? 1.0;
  }

  var namedProps:Map<String, StageProp> = new Map<String, StageProp>();
  var characters:Map<String, BaseCharacter> = new Map<String, BaseCharacter>();
  var boppers:Array<Bopper> = new Array<Bopper>();

  /**
   * The sprite built for each of the stage data's props, in the same order. `null` where a prop couldn't be built.
   */
  public var dataPropSprites:Array<Null<StageProp>> = [];

  /**
   * A custom function that can be set to override the default prop loading behavior.
   */
  public static var customPropLoader:Null<(StageProp, StageDataProp) -> Bool> = null;

  /**
   * Retrieve a list of all the asset paths required to load the stage.
   *
   * If you have a scripted class which initializes sprites, or plays sounds or something,
   * make sure you add them here so they get cached in the loading screen.
   *
   * @param type The type of asset to query
   * @param entryId The stage ID, used to look up the specific assets.
   * @param params The entry parameters, if any.
   * @return An array of asset paths, or empty if no assets of that type are required.
   */
  @:access(funkin.assets.Paths.raw)
  public static function queryAssets(type:funkin.assets.Assets.AssetType,
    entryId:String,
    ?params:StageEntryParams):Array<funkin.assets.Paths.AssetPath>
  {
    var results:Array<funkin.assets.Paths.AssetPath> = [];

    var _data:Null<StageData> = StageRegistry.instance.fetchEntry(entryId)._data;
    if (_data == null) return results;

    inline function appendExisting(asset:Null<AssetPath>):Void
    {
      if (asset != null && asset.exists()) results.pushUnique(asset);
    }

    inline function appendAtlasData(assetPath:String, renderType:String):Void
    {
      if (assetPath == null || assetPath == '') return;

      var library:String = Paths.getLibrary(assetPath);
      var key:String = Paths.stripLibrary(assetPath);

      switch (renderType.toLowerCase())
      {
        case 'sparrow':
          switch (type)
          {
            case IMAGE:
              appendExisting(funkin.assets.Paths.file(key, 'png', false, library));
            case XML:
              appendExisting(funkin.assets.Paths.file(key, 'xml', false, library));
            default:
          }

        case 'packer':
          switch (type)
          {
            case IMAGE:
              appendExisting(funkin.assets.Paths.file(key, 'png', false, library));
            case TEXT:
              appendExisting(funkin.assets.Paths.file(key, 'txt', false, library));
            default:
          }

        case 'animateatlas' | 'animate':
          var animationJson:AssetPath = funkin.assets.Paths.file('$key/Animation', 'json', false, library);
          if (animationJson.exists())
          {
            var atlasDirectory:String = haxe.io.Path.directory(animationJson.id);
            var allAssets:Array<AssetPath> = funkin.assets.Assets.list(type);

            for (asset in allAssets)
            {
              if (asset.library != library) continue;
              if (asset.id == atlasDirectory || asset.id.startsWith('$atlasDirectory/'))
              {
                results.pushUnique(asset);
              }
            }
          }

        default:
          if (type == IMAGE || type == XML || type == JSON || type == TEXT)
          {
            var raw:AssetPath = funkin.assets.Paths.raw(assetPath, false, library);
            if (raw.exists()) results.pushUnique(raw);
          }
      }
    }

    for (dataProp in _data.props)
    {
      appendAtlasData(dataProp.assetPath, dataProp.animType);
    }

    return results;
  }

  /**
   * The Stage elements get initialized at the beginning of the game.
   * They're used to cache the data needed to build the stage,
   * then accessed and fleshed out when the stage needs to be built.
   *
   * @param id
   */
  public function new(id:String, ?params:Dynamic)
  {
    super();

    this.id = id;
    _data = params?.data ?? _fetchData(id);

    if (_data == null)
    {
      throw 'Could not find stage data for stage id: $id';
    }
  }

  /**
   * Called when the player is moving into the PlayState where the song will be played.
   */
  public function onCreate(event:ScriptEvent):Void
  {
    buildStage();
    this.refresh();

    debugIconGroup = new FlxSpriteGroup();
    debugIconGroup.visible = false;
    debugIconGroup.zIndex = 1000000;
  }

  public var songEvents:Null<Array<funkin.data.song.SongData.SongEventData>> = null;

  /**
   * Called by the camera editor to reset the event state.
  **/
  public function onEventReset():Void
  {
  }

  public function resetStage():Void
  {
    // Reset positions of characters.
    if (getBoyfriend() != null)
    {
      // Reapply the camera offsets.
      var stageCharData:StageDataCharacter = _data.characters.bf;
      var finalScale:Float = getBoyfriend().getBaseScale() * stageCharData.scale;
      getBoyfriend().setScale(finalScale);
      getBoyfriend().resetCharacter(true);

      getBoyfriend().cameraFocusPoint.x += stageCharData.cameraOffsets[0];
      getBoyfriend().cameraFocusPoint.y += stageCharData.cameraOffsets[1];
    }
    else
    {
      log(' WARNING '.warning() + ' No boyfriend found while resetting stage.');
    }
    if (getGirlfriend() != null)
    {
      // Reapply the camera offsets.
      var stageCharData:StageDataCharacter = _data.characters.gf;
      var finalScale:Float = getGirlfriend().getBaseScale() * stageCharData.scale;
      getGirlfriend().setScale(finalScale);
      getGirlfriend().resetCharacter(true);

      getGirlfriend().cameraFocusPoint.x += stageCharData.cameraOffsets[0];
      getGirlfriend().cameraFocusPoint.y += stageCharData.cameraOffsets[1];
    }
    if (getDad() != null)
    {
      // Reapply the camera offsets.
      var stageCharData:StageDataCharacter = _data.characters.dad;
      var finalScale:Float = getDad().getBaseScale() * stageCharData.scale;
      getDad().setScale(finalScale);
      getDad().resetCharacter(true);

      getDad().cameraFocusPoint.x += stageCharData.cameraOffsets[0];
      getDad().cameraFocusPoint.y += stageCharData.cameraOffsets[1];
    }

    // Reset positions of named props.
    for (dataProp in _data.props)
    {
      // Fetch the prop.
      var prop:StageProp = getNamedProp(dataProp.name);

      if (prop != null)
      {
        // Reset the position.
        prop.x = dataProp.position[0];
        prop.y = dataProp.position[1];
        prop.zIndex = dataProp.zIndex;

        // Reset danceEvery value.
        if (Std.isOfType(prop, Bopper))
        {
          cast(prop, Bopper).danceEvery = dataProp.danceEvery;
        }
      }
    }

    // We can assume unnamed props are not moving.
  }

  /**
   * The default stage construction routine. Called when the stage is going to be played in.
   * Instantiates each prop and adds it to the stage, while setting its parameters.
   */
  function buildStage():Void
  {
    log('Building stage "${this.id}" for display...');

    this.debugIconGroup = new FlxSpriteGroup();
    dataPropSprites = [];

    for (dataProp in _data.props)
    {
      log('Placing prop ${dataProp.name} (${dataProp.assetPath})');

      var isSolidColor = dataProp.assetPath.startsWith('#');
      var isAnimated = dataProp.animations.length > 0;

      var propSprite:StageProp;
      if (dataProp.danceEvery != 0 || isAnimated)
      {
        propSprite = new Bopper(dataProp.danceEvery);
      }
      else
      {
        propSprite = new StageProp();
      }
      if (isAnimated)
      {
        // Initalize sprite frames.
        if (!(customPropLoader != null && customPropLoader(propSprite, dataProp))) switch (dataProp.animType)
        {
          case 'packer':
            var packerPath:String = funkin.assets.Paths.formatRelative(dataProp.assetPath, 'gameplay/stages/$id', Constants.EXT_IMAGE);
            propSprite.loadPacker(packerPath);
          case 'animateatlas':
            var atlasPath:String = funkin.assets.Paths.formatRelative(dataProp.assetPath, 'gameplay/stages/$id');
            propSprite.loadTextureAtlas(atlasPath, null, cast dataProp.atlasSettings);
          default: // 'sparrow'
            var sparrowPath:String = funkin.assets.Paths.formatRelative(dataProp.assetPath, 'gameplay/stages/$id', Constants.EXT_IMAGE);
            propSprite.loadSparrow(sparrowPath);
        }
      }
      else if (isSolidColor)
      {
        var width:Int = 1;
        var height:Int = 1;
        switch (dataProp.scale)
        {
          case Left(value):
            width = Std.int(value);
            height = Std.int(value);

          case Right(values):
            width = Std.int(values[0]);
            height = Std.int(values[1]);
        }
        propSprite.makeSolidColor(width, height, FlxColor.fromString(dataProp.assetPath));
      }
      else
      {
        // Initalize static sprite.
        var assetPath:String = funkin.assets.Paths.formatRelative(dataProp.assetPath, 'gameplay/stages/$id', 'png');
        if (!(customPropLoader != null && customPropLoader(propSprite, dataProp))) propSprite.loadTexture(assetPath);

        // Disables calls to update() for a performance boost.
        propSprite.active = false;
      }

      if (propSprite.frames == null || propSprite.frames.numFrames == 0)
      {
        @:privateAccess
        log(' ERROR '.error() + ' Could not build texture for prop. Check the asset path (assets/${dataProp.assetPath}).');
        dataPropSprites.push(null);
        continue;
      }

      if (!isSolidColor)
      {
        switch (dataProp.scale)
        {
          case Left(value):
            propSprite.scale.set(value, value);

          case Right(values):
            propSprite.scale.set(values[0], values[1]);
        }
      }
      propSprite.updateHitbox();

      propSprite.x = dataProp.position[0];
      propSprite.y = dataProp.position[1];

      propSprite.alpha = dataProp.alpha;

      // If pixel, disable antialiasing.
      propSprite.antialiasing = !dataProp.isPixel;

      // If pixel, we render it pixel perfect so there's less "mixels"
      // propSprite.pixelPerfectRender = dataProp.isPixel;
      // propSprite.pixelPerfectPosition = dataProp.isPixel;

      propSprite.scrollFactor.x = dataProp.scroll[0];
      propSprite.scrollFactor.y = dataProp.scroll[1];

      propSprite.angle = dataProp.angle;
      if (!isSolidColor) propSprite.color = FlxColor.fromString(dataProp.color);
      @:privateAccess propSprite.blend = BlendMode.fromString(dataProp.blend);

      propSprite.zIndex = dataProp.zIndex;

      propSprite.flipX = dataProp.flipX;
      propSprite.flipY = dataProp.flipY;

      switch (dataProp.animType)
      {
        case 'packer':
          for (propAnim in dataProp.animations)
          {
            propSprite.animation.add(propAnim.name, propAnim.frameIndices);

            if (Std.isOfType(propSprite, Bopper))
            {
              cast(propSprite, Bopper).setAnimationOffsets(propAnim.name, propAnim.offsets[0], propAnim.offsets[1]);
            }
          }
        case 'animateatlas':
          FlxAnimationUtil.addTextureAtlasAnimations(propSprite, dataProp.animations);
        default: // 'sparrow'
          FlxAnimationUtil.addAtlasAnimations(propSprite, dataProp.animations);
          if (Std.isOfType(propSprite, Bopper))
          {
            for (propAnim in dataProp.animations)
            {
              cast(propSprite, Bopper).setAnimationOffsets(propAnim.name, propAnim.offsets[0], propAnim.offsets[1]);
            }
          }
      }

      if (Std.isOfType(propSprite, Bopper))
      {
        for (propAnim in dataProp.animations)
        {
          cast(propSprite, Bopper).setAnimationOffsets(propAnim.name, propAnim.offsets[0], propAnim.offsets[1]);
        }

        if (!Std.isOfType(propSprite, BaseCharacter))
        {
          cast(propSprite, Bopper).originalPosition.x = dataProp.position[0];
          cast(propSprite, Bopper).originalPosition.y = dataProp.position[1];
        }
      }

      if (dataProp.startingAnimation != null && propSprite is Bopper)
      {
        cast(propSprite, Bopper).playAnimation(dataProp.startingAnimation);
      }

      dataPropSprites.push(propSprite);

      if (Std.isOfType(propSprite, BaseCharacter))
      {
        // Character stuff.
      }
      else if (Std.isOfType(propSprite, Bopper))
      {
        addBopper(cast propSprite, dataProp.name);
      }
      else
      {
        addProp(propSprite, dataProp.name);
      }
    }
  }

  /**
   * Add a sprite to the stage.
   * @param prop The sprite to add.
   * @param name (Optional) A unique name for the sprite.
   *   You can call `getNamedProp(name)` to retrieve it later.
   */
  public function addProp(prop:StageProp, ?name:String):Void
  {
    prop.vcamPoint = this.vcamPoint;
    if (name != null)
    {
      namedProps.set(name, prop);
      prop.name = name;
    }
    this.add(prop);
  }

  /**
   * Add a sprite to the stage which animates to the beat of the song.
   */
  public function addBopper(bopper:Bopper, ?name:String):Void
  {
    boppers.push(bopper);
    this.addProp(bopper, name);
    bopper.name = name;
  }

  /**
   * Refreshes the stage, by redoing the render order of all props.
   * It does this based on the `zIndex` of each prop.
   */
  public override function refresh():Void
  {
    // loop over and reapply vcam
    forEachAlive((prop:FlxSprite) ->
    {
      if (Std.isOfType(prop, FunkinSprite))
      {
        var funkProp:FunkinSprite = cast prop;
        funkProp.vcamPoint = vcamPoint;
      }
      if (Std.isOfType(prop, FunkinGroup))
      {
        var funkGroup:FunkinGroup<FlxSprite> = cast prop;
        funkGroup.vcamPoint = vcamPoint;
        // go through children
        for (child in funkGroup.children)
        {
          if (Std.isOfType(child, FunkinSprite))
          {
            var funkChild:FunkinSprite = cast child;
            funkChild.vcamPoint = vcamPoint;
          }
        }
      }
    });

    super.refresh();
  }

  /**
   * Sets a shader for each prop in the stage
   * @param shader The shader to apply to each prop
   */
  public function setShader(shader:FlxShader):Void
  {
    forEachAlive(function(prop:FlxSprite)
    {
      prop.shader = shader;
    });
  }

  /**
   * Adjusts the position and other properties of the soon-to-be child of this sprite group.
   * Private helper to avoid duplicate code in `add()` and `insert()`.
   *
   * @param	Sprite	The sprite or sprite group that is about to be added or inserted into the group.
   */
  override function preAdd(Sprite:FlxSprite):Void
  {
    if (Sprite == null) return;
    var sprite:FlxSprite = cast Sprite;
    sprite.x += x;
    sprite.y += y;
    sprite.alpha *= alpha;
    // Don't override scroll factors.
    // sprite.scrollFactor.copyFrom(scrollFactor);
    sprite.cameras = _cameras; // _cameras instead of cameras because get_cameras() will not return null

    if (clipRect != null) clipRectTransform(sprite, clipRect);
  }

  var debugIconGroup:FlxSpriteGroup;

  /**
   * Used by the PlayState to add a character to the stage.
   */
  public function addCharacter(character:BaseCharacter, charType:CharacterType):Void
  {
    if (character == null) return;

    #if FEATURE_DEBUG_FUNCTIONS
    // Temporary marker that shows where the character's location is relative to.
    // Should display at the stage position of the character (before any offsets).
    // TODO: Make this a toggle? It's useful to turn on from time to time.
    var debugIcon:FlxSprite = new FlxSprite(0, 0);
    var debugIcon2:FlxSprite = new FlxSprite(0, 0);
    debugIcon.makeGraphic(8, 8, 0xffff00ff);
    debugIcon2.makeGraphic(8, 8, 0xff00ffff);
    debugIcon.visible = true;
    debugIcon2.visible = true;
    debugIcon.zIndex = 1000000;
    debugIcon2.zIndex = 1000000;
    #end

    // Apply position and z-index.
    var stageCharData:StageDataCharacter = null;
    switch (charType)
    {
      case BF:
        this.characters.set('bf', character);
        stageCharData = _data.characters.bf;
        character.flipX = !character.getDataFlipX();
        character.name = 'bf';
        if (PlayState.instance != null) character.initHealthIcon(false);
      case GF:
        this.characters.set('gf', character);
        stageCharData = _data.characters.gf;
        character.flipX = character.getDataFlipX();
        character.name = 'gf';
      case DAD:
        this.characters.set('dad', character);
        stageCharData = _data.characters.dad;
        character.flipX = character.getDataFlipX();
        character.name = 'dad';
        if (PlayState.instance != null) character.initHealthIcon(true);
      default:
        this.characters.set(character.characterId, character);
    }

    // Reset the character before adding it to the stage.
    // This ensures positioning is based on the idle animation.
    character.resetCharacter(true);
    character.vcamPoint = this.vcamPoint;

    if (stageCharData != null)
    {
      character.zIndex = stageCharData.zIndex;

      // Start with the per-stage character position.
      // Subtracting the origin ensures characters are positioned relative to their feet.
      // Subtracting the global offset allows positioning on a per-character basis.
      // We previously applied the global offset here but that is now done elsewhere.
      character.x = stageCharData.position[0] - character.characterOrigin.x;
      character.y = stageCharData.position[1] - character.characterOrigin.y;

      var finalScale = character.getBaseScale() * stageCharData.scale;
      character.setScale(finalScale); // Don't use scale.set for characters!
      character.originalPosition.set(character.x, character.y);

      // Reset the camera focus point to be based on the new original position.
      character.resetCameraFocusPoint();

      character.cameraFocusPoint.x += stageCharData.cameraOffsets[0];
      character.cameraFocusPoint.y += stageCharData.cameraOffsets[1];

      character.scrollFactor.x = stageCharData.scroll[0];
      character.scrollFactor.y = stageCharData.scroll[1];

      character.alpha = stageCharData.alpha;
      character.angle = stageCharData.angle;

      #if FEATURE_DEBUG_FUNCTIONS
      // Draw the debug icon at the character's feet.
      if (charType == BF || charType == DAD)
      {
        debugIcon.x = stageCharData.position[0];
        debugIcon.y = stageCharData.position[1];
        debugIcon2.x = character.x;
        debugIcon2.y = character.y;
      }
      #end
    }

    // Set the characters type
    character.characterType = charType;

    // Add the character to the scene.
    this.add(character);

    if (PlayState.instance != null)
    {
      var event:ScriptEvent = ScriptEvent.get(ADDED);
      ScriptEventDispatcher.callEvent(character, event);
      event.finish();

      #if FEATURE_DEBUG_FUNCTIONS
      debugIconGroup.add(debugIcon);
      debugIconGroup.add(debugIcon2);
      #end
    }
  }

  /**
   * Get the position of the girlfriend character, as defined in the stage data.
   * @return An FlxPoint position.
   */
  public inline function getGirlfriendPosition():FlxPoint
  {
    return FlxPoint.weak(_data.characters.gf.position[0], _data.characters.gf.position[1]);
  }

  /**
   * Get the position of the boyfriend character, as defined in the stage data.
   * @return An FlxPoint position.
   */
  public inline function getBoyfriendPosition():FlxPoint
  {
    return FlxPoint.weak(_data.characters.bf.position[0], _data.characters.bf.position[1]);
  }

  /**
   * Get the position of the dad character, as defined in the stage data.
   * @return An FlxPoint position.
   */
  public inline function getDadPosition():FlxPoint
  {
    return FlxPoint.weak(_data.characters.dad.position[0], _data.characters.dad.position[1]);
  }

  /**
   * Get the scrollFactor of the girlfriend character, as defined in the stage data.
   */
  public inline function getGirlfriendScroll():FlxPoint
  {
    return FlxPoint.weak(_data.characters.gf.scroll[0], _data.characters.gf.scroll[1]);
  }

  /**
   * Get the scrollFactor of the boyfriend character, as defined in the stage data.
   */
  public inline function getBoyfriendScroll():FlxPoint
  {
    return FlxPoint.weak(_data.characters.bf.scroll[0], _data.characters.bf.scroll[1]);
  }

  /**
   * Get the scrollFactor of the dad character, as defined in the stage data.
   */
  public inline function getDadScroll():FlxPoint
  {
    return FlxPoint.weak(_data.characters.dad.scroll[0], _data.characters.dad.scroll[1]);
  }

  /**
   * Get the zIndex of the girlfriend character, as defined in the stage data.
   */
  public inline function getGirlfriendIndex():Int
  {
    return (_data.characters.gf.zIndex);
  }

  /**
   * Get the zIndex of the boyfriend character, as defined in the stage data.
   */
  public inline function getBoyfriendIndex():Int
  {
    return (_data.characters.bf.zIndex);
  }

  /**
   * Get the zIndex of the dad character, as defined in the stage data.
   */
  public inline function getDadIndex():Int
  {
    return (_data.characters.dad.zIndex);
  }

  /**
   * Retrieves a given character from the stage.
   */
  public function getCharacter(id:String):Null<BaseCharacter>
  {
    return this.characters.get(id);
  }

  /**
   * Retrieve the Boyfriend character.
   * @param pop If true, the character will be removed from the stage as well.
   * @return The Boyfriend character.
   */
  public function getBoyfriend(pop:Bool = false):Null<BaseCharacter>
  {
    if (pop)
    {
      var boyfriend:BaseCharacter = getCharacter('bf') ?? return null;

      // Remove the character from the stage.
      this.remove(boyfriend);
      this.characters.remove('bf');

      return boyfriend;
    }
    else
    {
      return getCharacter('bf');
    }
  }

  /**
   * Retrieve the player/Boyfriend character.
   * @param pop If true, the character will be removed from the stage as well.
   * @return The player/Boyfriend character.
   */
  public function getPlayer(pop:Bool = false):Null<BaseCharacter>
  {
    return getBoyfriend(pop);
  }

  /**
   * Retrieve the Girlfriend character.
   * @param pop If true, the character will be removed from the stage as well.
   * @return The Girlfriend character.
   */
  public function getGirlfriend(pop:Bool = false):Null<BaseCharacter>
  {
    if (pop)
    {
      var girlfriend:BaseCharacter = getCharacter('gf') ?? return null;

      // Remove the character from the stage.
      this.remove(girlfriend);
      this.characters.remove('gf');

      return girlfriend;
    }
    else
    {
      return getCharacter('gf');
    }
  }

  /**
   * Retrieve the Dad character.
   * @param pop If true, the character will be removed from the stage as well.
   * @return The Dad character.
   */
  public function getDad(pop:Bool = false):Null<BaseCharacter>
  {
    if (pop)
    {
      var dad:BaseCharacter = getCharacter('dad') ?? return null;

      // Remove the character from the stage.
      this.remove(dad);
      this.characters.remove('dad');

      return dad;
    }
    else
    {
      return getCharacter('dad');
    }
  }

  /**
   * Retrieve the opponent/Dad character.
   * @param pop If true, the character will be removed from the stage as well.
   * @return The opponent character.
   */
  public function getOpponent(pop:Bool = false):Null<BaseCharacter>
  {
    return getDad(pop);
  }

  /**
   * Retrieve a specific prop by the name assigned in the JSON file.
   * @param name The name of the prop to retrieve.
   * @return The corresponding FlxSprite.
   */
  public function getNamedProp(name:String):Null<StageProp>
  {
    return this.namedProps.get(name);
  }

  /**
   * Pause the animations of ALL sprites in this group.
   */
  public function pause():Void
  {
    forEachAlive(function(prop:FlxSprite)
    {
      if (prop.animation != null) prop.animation.pause();
    });
  }

  /**
   * Resume the animations of ALL sprites in this group.
   */
  public function resume():Void
  {
    forEachAlive(function(prop:FlxSprite)
    {
      if (prop.animation != null) prop.animation.resume();
    });
  }

  /**
   * Retrieve a list of all the asset paths required to load the stage.
   * Override this in a scripted class to ensure that all necessary assets are loaded!
   *
   * @return An array of file names.
   */
  public function fetchAssetPaths():Array<String>
  {
    var result:Array<String> = [];
    for (dataProp in _data.props)
    {
      result.push(Paths.image(dataProp.assetPath).toString());
    }
    return result;
  }

  /**
   * Dispatch an event to all the characters in the stage.
   * @param event The script event to dispatch.
   */
  public function dispatchToCharacters(event:ScriptEvent):Void
  {
    if (characters.exists('dad')) dispatchToCharacter('dad', event);
    if (characters.exists('bf')) dispatchToCharacter('bf', event);
    if (characters.exists('gf')) dispatchToCharacter('gf', event);

    for (characterId in characters.keys())
    {
      if (characterId == 'dad' || characterId == 'bf' || characterId == 'gf') continue;
      dispatchToCharacter(characterId, event);
    }
  }

  /**
   * Dispatch an event to a specific character.
   * @param characterId The ID of the character to dispatch to.
   * @param event The script event to dispatch.
   */
  public function dispatchToCharacter(characterId:String, event:ScriptEvent):Void
  {
    var character:Null<BaseCharacter> = getCharacter(characterId);
    if (character != null)
    {
      ScriptEventDispatcher.callEvent(character, event);
    }
  }

  /**
   * onDestroy gets called when the player is leaving the PlayState,
   * and is used to clean up any objects that need to be destroyed.
   */
  public function onDestroy(event:ScriptEvent):Void
  {
    // Make sure to call kill() when returning a stage to cache,
    // and destroy() only when performing a hard cache refresh.
    kill();

    for (prop in this.namedProps)
    {
      if (prop != null)
      {
        remove(prop);
        prop.kill();
        prop.destroy();
      }
    }
    namedProps.clear();
    dataPropSprites = [];

    for (char in this.characters)
    {
      if (char != null)
      {
        remove(char);
        char.kill();
        char.destroy();
      }
    }
    characters.clear();

    for (bopper in boppers)
    {
      if (bopper != null)
      {
        remove(bopper);
        bopper.kill();
        bopper.destroy();
      }
    }
    boppers = [];

    if (group != null)
    {
      for (sprite in this.group)
      {
        if (sprite != null)
        {
          sprite.kill();
          sprite.destroy();
          remove(sprite);
        }
      }
      group.clear();
    }

    if (debugIconGroup != null && debugIconGroup.group != null)
    {
      debugIconGroup.kill();
    }
    else
    {
      debugIconGroup = null;
    }
  }

  /**
   * A function that gets called once per step in the song.
   * @param curStep The current step number.
   */
  public function onStepHit(event:SongTimeScriptEvent):Void
  {
  }

  /**
   * A function that gets called once per beat in the song (once every four steps).
   * @param curStep The current beat number.
   */
  public function onBeatHit(event:SongTimeScriptEvent):Void
  {
  }

  public function onUpdate(event:UpdateScriptEvent)
  {
  }

  override public function kill()
  {
    _skipTransformChildren = true;
    alive = false;
    exists = false;
    _skipTransformChildren = false;
    if (group != null) group.kill();
  }

  override public function toString():String
  {
    return 'Stage($id)';
  }

  override public function destroy():Void
  {
    trace(' WARNING '.warning() + ' Tried to destroy the singleton Stage instance! This will break the level.');
  }

  override public function remove(sprite:FlxSprite, splice:Bool = false):FlxSprite
  {
    if (sprite == null || !(sprite is FlxSprite)) return sprite;

    sprite.x -= x;
    sprite.y -= y;
    sprite.cameras = null;

    if (group != null) group.remove(sprite, splice);

    return sprite;
  }

  public function onScriptEvent(event:ScriptEvent)
  {
    // Ensure all custom events get broadcast to the elements of the stage.
    // If we do it here, we don't have to add a handler to EACH script event function.
    for (bopper in boppers)
    {
      ScriptEventDispatcher.callEvent(bopper, event);
    }
  }

  public function onPause(event:PauseScriptEvent)
  {
  }

  public function onResume(event:ScriptEvent)
  {
  }

  public function onSongStart(event:ScriptEvent)
  {
  }

  public function onSongEnd(event:ScriptEvent)
  {
  }

  public function onGameOver(event:ScriptEvent)
  {
  }

  public function onCountdownStart(event:CountdownScriptEvent)
  {
  }

  public function onCountdownStep(event:CountdownScriptEvent)
  {
  }

  public function onCountdownEnd(event:CountdownScriptEvent)
  {
  }

  public function onNoteIncoming(event:NoteScriptEvent)
  {
  }

  public function onNoteHit(event:HitNoteScriptEvent)
  {
  }

  public function onNoteMiss(event:NoteScriptEvent)
  {
  }

  public function onNoteHoldHit(event:HoldNoteScriptEvent)
  {
  }

  public function onNoteHoldDrop(event:HoldNoteScriptEvent)
  {
  }

  public function onSongEvent(event:SongEventScriptEvent)
  {
  }

  public function onCustomEvent(event:CustomEventScriptEvent)
  {
  }

  public function onNoteGhostMiss(event:GhostMissNoteScriptEvent)
  {
  }

  public function onSongLoaded(event:SongLoadScriptEvent)
  {
  }

  public function onSongRetry(event:SongRetryEvent)
  {
  }

  static function log(message:String):Void
  {
    trace(' STAGE '.bold().bg_red() + ' $message');
  }
}
