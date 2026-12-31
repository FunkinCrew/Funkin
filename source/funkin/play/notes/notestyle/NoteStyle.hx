package funkin.play.notes.notestyle;

import haxe.io.Path;
import funkin.play.Countdown;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.frames.FlxFramesCollection;
import funkin.data.animation.AnimationData;
import funkin.data.IRegistryEntry;
import funkin.graphics.FunkinSprite;
import funkin.data.notestyle.NoteStyleData;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.util.assets.FlxAnimationUtil;
import funkin.modding.IScriptedClass.IPlayStateScriptedClass;
import funkin.modding.events.ScriptEvent;
//
// ~PATHS~
//
import funkin.assets.Assets;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths;

using funkin.data.animation.AnimationData.AnimationDataUtil;

/**
 * Holds the data for what assets to use for a note style,
 * and provides convenience methods for building sprites based on them.
 */
@:nullSafety
class NoteStyle implements IPlayStateScriptedClass implements IRegistryEntry<NoteStyleData>
{
  /**
   * Note style data as parsed from the JSON file.
   */
  public final _data:NoteStyleData;

  /**
   * The note style to use if this one doesn't have a certain asset.
   * This can be recursive, ehe.
   */
  var fallback(get, never):Null<NoteStyle>;

  function get_fallback():Null<NoteStyle>
  {
    if (_data == null || _data.fallback == null) return null;
    return NoteStyleRegistry.instance.fetchEntry(_data.fallback);
  }

  /**
   * Determine a list of the assets of the given type that are required to display this note style.
   * @param type The type of asset to query.
   * @return The list of assets to query.
   */
  public static function queryAssets(type:AssetType, entryId:String, ?params:NoteStyleEntryParams):Array<AssetPath>
  {
    var style = NoteStyleRegistry.instance.fetchEntry(entryId, params);
    if (style == null) return [];

    switch (type)
    {
      case IMAGE:
        var paths = [
          // TODO: Make these functions return asset paths directly, then rewrite queryAssets properly!

          // Note sprites
          style.getNoteAssetPath(),
          style.getHoldNoteAssetPath(),
          style.getStrumlineRenderType() == 'sparrow' ? style.getStrumlineAssetPath() : null,
          style.getSplashAssetPath(),

          // Countdown sprites
          style.buildCountdownSpritePath(THREE),
          style.buildCountdownSpritePath(TWO),
          style.buildCountdownSpritePath(ONE),
          style.buildCountdownSpritePath(GO),

          // Judgement sprites
          style.buildJudgementSpritePath('sick'),
          style.buildJudgementSpritePath('good'),
          style.buildJudgementSpritePath('bad'),
          style.buildJudgementSpritePath('shit'),

          // Hold cover sprites
          style.getHoldCoverDirectionAssetPath(NoteDirection.LEFT),
          style.getHoldCoverDirectionAssetPath(NoteDirection.DOWN),
          style.getHoldCoverDirectionAssetPath(NoteDirection.UP),
          style.getHoldCoverDirectionAssetPath(NoteDirection.RIGHT),
        ].filterNull();

        if (style.getStrumlineRenderType() == 'animateatlas' && !StringTools.isBlank(style._data?.assets?.noteStrumline?.assetPath))
        {
          paths.append(Paths.animateAtlas(style._data?.assets?.noteStrumline?.assetPath ?? '', false).image());
        }

        // Combo count sprites
        paths.append([for (i in 0...10) style.buildComboNumSpritePath(i)].filterNull());

        return paths;
      case XML:
        return [
          style.getNoteAssetPath(),
          style.getHoldNoteAssetPath(),
          style.getStrumlineRenderType() == 'sparrow' ? style.getStrumlineAssetPath() : null,
          style.getSplashAssetPath(),
          style.getHoldCoverDirectionAssetPath(NoteDirection.LEFT),
          style.getHoldCoverDirectionAssetPath(NoteDirection.DOWN),
          style.getHoldCoverDirectionAssetPath(NoteDirection.UP),
          style.getHoldCoverDirectionAssetPath(NoteDirection.RIGHT),
        ].map((path) ->
        {
          if (path == null) return null;
          var xmlPath = path.withAssetType(XML);
          if (!xmlPath.exists()) return null;
          return xmlPath;
        }).filterNull();
      case JSON:
        if (style.getStrumlineRenderType() != 'animateatlas' || StringTools.isBlank(style._data?.assets?.noteStrumline?.assetPath)) return [];
        return Paths.animateAtlas(style._data?.assets?.noteStrumline?.assetPath ?? '', false).json();
      case SOUND:
        return [
          style.getCountdownSoundPath(THREE),
          style.getCountdownSoundPath(TWO),
          style.getCountdownSoundPath(ONE),
          style.getCountdownSoundPath(GO)
        ].filterNull();
      default:
        return [];
    }
  }

  /**
   * @param id The ID of the JSON file to parse.
   */
  public function new(id:String, ?params:Dynamic)
  {
    this.id = id;
    _data = _fetchData(id);
  }

  /**
   * Get the readable name of the note style.
   * @return String
   */
  public function getName():String
  {
    return _data.name;
  }

  /**
   * Get the author of the note style.
   * @return String
   */
  public function getAuthor():String
  {
    return _data.author;
  }

  /**
   * Get the note style ID of the parent note style.
   * @return The string ID, or `null` if there is no parent.
   */
  public function getFallbackID():Null<String>
  {
    return _data.fallback;
  }

  public function buildNoteSprite(target:NoteSprite):Void
  {
    // Apply the note sprite frames.
    var atlas:Null<FlxAtlasFrames> = buildNoteFrames(false);

    if (atlas == null)
    {
      throw 'Could not load spritesheet for note style: $id';
    }

    var needsRebuild:Bool = target.frames != atlas || target.builtNoteStyleId != id;

    if (needsRebuild)
    {
      target.frames = atlas;
    }

    target.antialiasing = !isNotePixel();

    var noteOffsets:Array<Float> = getNoteOffsets();
    target.offset.set(noteOffsets[0], noteOffsets[1]);

    // Apply the animations.
    if (needsRebuild)
    {
      buildNoteAnimations(target);
      target.builtNoteStyleId = id;
    }

    // Set the scale.
    var scale = getNoteScale();
    target.scale.set(scale, scale);
    target.updateHitbox();
  }

  var noteFrames:Null<FlxAtlasFrames> = null;

  function buildNoteFrames(force:Bool = false):Null<FlxAtlasFrames>
  {
    var noteAssetPath = getNoteAssetPath();
    if (noteAssetPath == null)
    {
      trace(' NOTE STYLE '.bg_note_up().bold() + '   WARNING '.warning() + 'Note asset path not found: ${id}');
      return null;
    }

    if (!Assets.isFlxGraphicCached(noteAssetPath))
    {
      trace(' NOTE STYLE '.bg_note_up().bold() + '   WARNING '.warning() + 'Note texture is not cached: ${noteAssetPath.toString()}');
    }

    // Purge the note frames if the cached atlas is invalid.
    @:nullSafety(Off)
    {
      if (noteFrames?.parent?.isDestroyed ?? true) noteFrames = null;
    }

    if (noteFrames != null && !force) return noteFrames;

    noteFrames = Assets.getSparrowAtlas(noteAssetPath);

    if (noteFrames == null)
    {
      throw 'Could not load note frames for note style: $id';
    }

    return noteFrames;
  }

  function buildAssetPathByString(path:String, ext:String):AssetPath
  {
    var filePath:String = Path.withoutExtension(path);
    var lib:Null<String> = null;

    var parts = filePath.split(Constants.LIBRARY_SEPARATOR) ?? [];

    if (parts.length == 2)
    {
      lib = parts[0];
      filePath = parts[1];
    }

    return Paths.file(filePath, ext, false, lib);
  }

  public function getNoteAssetPath():Null<AssetPath>
  {
    var rawPath:Null<String> = _data?.assets?.note?.assetPath;
    if (rawPath == null || StringTools.isBlank(rawPath))
    {
      return fallback?.getNoteAssetPath();
    }

    var path:AssetPath = buildAssetPathByString(rawPath, Constants.EXT_IMAGE);
    if (path.exists()) return path;

    return null;
  }

  function buildNoteAnimations(target:NoteSprite):Void
  {
    var leftData:Null<AnimationData> = fetchNoteAnimationData(LEFT);
    if (leftData != null) target.animation.addByPrefix(
      'purpleScroll',
      leftData.prefix ?? '',
      leftData.frameRate ?? 24,
      leftData.looped ?? false,
      leftData.flipX,
      leftData.flipY
    );
    var downData:Null<AnimationData> = fetchNoteAnimationData(DOWN);
    if (downData != null) target.animation.addByPrefix(
      'blueScroll',
      downData.prefix ?? '',
      downData.frameRate ?? 24,
      downData.looped ?? false,
      downData.flipX,
      downData.flipY
    );
    var upData:Null<AnimationData> = fetchNoteAnimationData(UP);
    if (upData != null) target.animation.addByPrefix(
      'greenScroll',
      upData.prefix ?? '',
      upData.frameRate ?? 24,
      upData.looped ?? false,
      upData.flipX,
      upData.flipY
    );
    var rightData:Null<AnimationData> = fetchNoteAnimationData(RIGHT);
    if (rightData != null) target.animation.addByPrefix(
      'redScroll',
      rightData.prefix ?? '',
      rightData.frameRate ?? 24,
      rightData.looped ?? false,
      rightData.flipX,
      rightData.flipY
    );
  }

  public function isNoteAnimated():Bool
  {
    return _data.assets?.note?.animated ?? fallback?.isNoteAnimated() ?? false;
  }

  public function isNotePixel():Bool
  {
    return _data?.assets?.note?.isPixel ?? fallback?.isNotePixel() ?? false;
  }

  public function getNoteScale():Float
  {
    return _data.assets?.note?.scale ?? fallback?.getNoteScale() ?? 1.0;
  }

  static final ZERO_OFFSETS:Array<Float> = [0.0, 0.0];

  public function getNoteOffsets():Array<Float>
  {
    return _data?.assets?.note?.offsets ?? fallback?.getNoteOffsets() ?? ZERO_OFFSETS;
  }

  function fetchNoteAnimationData(dir:NoteDirection):Null<AnimationData>
  {
    var result:Null<AnimationData> = switch (dir)
    {
      case LEFT:
        _data.assets?.note?.data?.left?.toNamed();
      case DOWN:
        _data.assets?.note?.data?.down?.toNamed();
      case UP:
        _data.assets?.note?.data?.up?.toNamed();
      case RIGHT:
        _data.assets?.note?.data?.right?.toNamed();
    };

    return result ?? fallback?.fetchNoteAnimationData(dir);
  }

  public function getHoldNoteAssetPath():Null<AssetPath>
  {
    var rawPath:Null<String> = _data?.assets?.holdNote?.assetPath;
    if (rawPath == null || StringTools.isBlank(rawPath))
    {
      return fallback?.getHoldNoteAssetPath();
    }

    var path:AssetPath = buildAssetPathByString(rawPath, Constants.EXT_IMAGE);
    if (path.exists()) return path;

    return null;
  }

  public function isHoldNotePixel():Bool
  {
    return _data?.assets?.holdNote?.isPixel ?? fallback?.isHoldNotePixel() ?? false;
  }

  public function fetchHoldNoteScale():Float
  {
    return _data?.assets?.holdNote?.scale ?? fallback?.fetchHoldNoteScale() ?? 1.0;
  }

  public function getHoldNoteOffsets(?direction:NoteDirection):Array<Float>
  {
    if (direction == null)
    {
      return _data?.assets?.holdNote?.offsets ?? fallback?.getHoldNoteOffsets() ?? ZERO_OFFSETS;
    }

    return switch (direction)
    {
      case LEFT:
        _data?.assets?.holdNote?.data?.leftOffsets ?? fallback?.getHoldNoteOffsets(direction) ?? _data?.assets?.holdNote?.offsets ?? ZERO_OFFSETS;
      case DOWN:
        _data?.assets?.holdNote?.data?.downOffsets ?? fallback?.getHoldNoteOffsets(direction) ?? _data?.assets?.holdNote?.offsets ?? ZERO_OFFSETS;
      case UP:
        _data?.assets?.holdNote?.data?.upOffsets ?? fallback?.getHoldNoteOffsets(direction) ?? _data?.assets?.holdNote?.offsets ?? ZERO_OFFSETS;
      case RIGHT:
        _data?.assets?.holdNote?.data?.rightOffsets ?? fallback?.getHoldNoteOffsets(direction) ?? _data?.assets?.holdNote?.offsets ?? ZERO_OFFSETS;
    }
  }

  public function applyStrumlineFrames(target:StrumlineNote):Void
  {
    var renderType:String = getStrumlineRenderType();
    switch (renderType)
    {
      case 'sparrow':
        target.loadSparrow(getStrumlineAssetPathRaw());
      case 'animateatlas':
        target.loadTextureAtlas(getStrumlineAssetPathRaw(), null, cast getStrumlineAtlasSettings());
    }

    var strumlineScale:Float = getStrumlineScale();
    target.scale.set(strumlineScale, strumlineScale);
    target.antialiasing = !isStrumlinePixel();
  }

  public function getStrumlineAssetPathRaw():String
  {
    var rawPath:Null<String> = _data?.assets?.noteStrumline?.assetPath;
    if (rawPath == null || StringTools.isBlank(rawPath))
    {
      return fallback?.getStrumlineAssetPathRaw() ?? '';
    }
    return rawPath;
  }

  public function getStrumlineAssetPath():Null<AssetPath>
  {
    var rawPath:Null<String> = getStrumlineAssetPathRaw();

    var path:AssetPath = buildAssetPathByString(rawPath, Constants.EXT_IMAGE);
    if (path.exists()) return path;

    return null;
  }

  public function applyStrumlineAnimations(target:StrumlineNote, dir:NoteDirection, renderType:String):Void
  {
    if (renderType == 'sparrow')
    {
      FlxAnimationUtil.addAtlasAnimations(target, getStrumlineAnimationData(dir));
    }
    else if (renderType == 'animateatlas')
    {
      FlxAnimationUtil.addTextureAtlasAnimations(target, getStrumlineAnimationData(dir));
    }
  }

  public function getStrumlineRenderType():String
  {
    return _data?.assets?.noteStrumline?.renderType ?? fallback?.getStrumlineRenderType() ?? 'sparrow';
  }

  public function isStrumlinePixel():Bool
  {
    return _data?.assets?.noteStrumline?.isPixel ?? fallback?.isStrumlinePixel() ?? false;
  }

  public function getStrumlineAtlasSettings():funkin.data.stage.StageData.TextureAtlasData
  {
    return _data?.assets?.noteStrumline?.atlasSettings ?? fallback?.getStrumlineAtlasSettings() ?? {};
  }

  /**
   * Fetch the animation data for the strumline.
   * NOTE: This function only queries the fallback note style if all the animations are missing for a given direction.
   *
   * @param dir The direction to fetch the animation data for.
   * @return The animation data for the strumline in that direction.
   */
  function getStrumlineAnimationData(dir:NoteDirection):Array<AnimationData>
  {
    var result:Array<Null<AnimationData>> = switch (dir)
    {
      case NoteDirection.LEFT:
        [
          _data.assets.noteStrumline?.data?.leftStatic?.toNamed('static'),
          _data.assets.noteStrumline?.data?.leftPress?.toNamed('press'),
          _data.assets.noteStrumline?.data?.leftConfirm?.toNamed('confirm'),
          _data.assets.noteStrumline?.data?.leftConfirmHold?.toNamed('confirm-hold'),
        ];
      case NoteDirection.DOWN:
        [
          _data.assets.noteStrumline?.data?.downStatic?.toNamed('static'),
          _data.assets.noteStrumline?.data?.downPress?.toNamed('press'),
          _data.assets.noteStrumline?.data?.downConfirm?.toNamed('confirm'),
          _data.assets.noteStrumline?.data?.downConfirmHold?.toNamed('confirm-hold'),
        ];
      case NoteDirection.UP:
        [
          _data.assets.noteStrumline?.data?.upStatic?.toNamed('static'),
          _data.assets.noteStrumline?.data?.upPress?.toNamed('press'),
          _data.assets.noteStrumline?.data?.upConfirm?.toNamed('confirm'),
          _data.assets.noteStrumline?.data?.upConfirmHold?.toNamed('confirm-hold'),
        ];
      case NoteDirection.RIGHT:
        [
          _data.assets.noteStrumline?.data?.rightStatic?.toNamed('static'),
          _data.assets.noteStrumline?.data?.rightPress?.toNamed('press'),
          _data.assets.noteStrumline?.data?.rightConfirm?.toNamed('confirm'),
          _data.assets.noteStrumline?.data?.rightConfirmHold?.toNamed('confirm-hold'),
        ];
      default:
        [];
    };

    // New variable so we can change the type.
    var filteredResult:Array<AnimationData> = thx.Arrays.filterNull(result);

    if (filteredResult.length == 0) return fallback?.getStrumlineAnimationData(dir) ?? [];

    return filteredResult;
  }

  public function getStrumlineOffsets():Array<Float>
  {
    return _data?.assets?.noteStrumline?.offsets ?? fallback?.getStrumlineOffsets() ?? [0.0, 0.0];
  }

  public function applyStrumlineOffsets(target:StrumlineNote):Void
  {
    var offsets = getStrumlineOffsets();
    target.x += offsets[0];
  }

  public function getStrumlineScale():Float
  {
    return _data?.assets?.noteStrumline?.scale ?? fallback?.getStrumlineScale() ?? 1.0;
  }

  public function isNoteSplashEnabled():Bool
  {
    return _data?.assets?.noteSplash?.data?.enabled ?? fallback?.isNoteSplashEnabled() ?? false;
  }

  public function isHoldNoteCoverEnabled():Bool
  {
    return _data?.assets?.holdNoteCover?.data?.enabled ?? fallback?.isHoldNoteCoverEnabled() ?? false;
  }

  /**
   * Build a sprite for the given step of the countdown.
   * @param step
   * @return A `FunkinSprite`, or `null` if no graphic is available for this step.
   */
  public function buildCountdownSprite(step:Countdown.CountdownStep):Null<FunkinSprite>
  {
    var result = new FunkinSprite();

    switch (step)
    {
      case THREE:
        if (_data.assets.countdownThree == null) return fallback?.buildCountdownSprite(step);
        var assetPath = buildCountdownSpritePath(step);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.countdownThree?.scale ?? 1.0;
        result.scale.y = _data.assets.countdownThree?.scale ?? 1.0;
      case TWO:
        if (_data.assets.countdownTwo == null) return fallback?.buildCountdownSprite(step);
        var assetPath = buildCountdownSpritePath(step);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.countdownTwo?.scale ?? 1.0;
        result.scale.y = _data.assets.countdownTwo?.scale ?? 1.0;
      case ONE:
        if (_data.assets.countdownOne == null) return fallback?.buildCountdownSprite(step);
        var assetPath = buildCountdownSpritePath(step);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.countdownOne?.scale ?? 1.0;
        result.scale.y = _data.assets.countdownOne?.scale ?? 1.0;
      case GO:
        if (_data.assets.countdownGo == null) return fallback?.buildCountdownSprite(step);
        var assetPath = buildCountdownSpritePath(step);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.countdownGo?.scale ?? 1.0;
        result.scale.y = _data.assets.countdownGo?.scale ?? 1.0;
      default:
        // TODO: Do something here?
        return null;
    }

    result.scrollFactor.set(0, 0);
    result.antialiasing = !isCountdownSpritePixel(step);
    result.updateHitbox();

    return result;
  }

  public function buildCountdownSpritePath(step:Countdown.CountdownStep):Null<AssetPath>
  {
    var basePath:Null<String> = null;
    switch (step)
    {
      case THREE:
        basePath = _data.assets.countdownThree?.assetPath;
      case TWO:
        basePath = _data.assets.countdownTwo?.assetPath;
      case ONE:
        basePath = _data.assets.countdownOne?.assetPath;
      case GO:
        basePath = _data.assets.countdownGo?.assetPath;
      default:
        basePath = null;
    }

    if (basePath == null || StringTools.isBlank(basePath)) return fallback?.buildCountdownSpritePath(step);

    var path:AssetPath = buildAssetPathByString(basePath, Constants.EXT_IMAGE);
    if (path.exists()) return path;

    return null;
  }

  public function isCountdownSpritePixel(step:Countdown.CountdownStep):Bool
  {
    switch (step)
    {
      case THREE:
        var result = _data.assets.countdownThree?.isPixel;
        if (result == null) result = fallback?.isCountdownSpritePixel(step) ?? false;
        return result;
      case TWO:
        var result = _data.assets.countdownTwo?.isPixel;
        if (result == null) result = fallback?.isCountdownSpritePixel(step) ?? false;
        return result;
      case ONE:
        var result = _data.assets.countdownOne?.isPixel;
        if (result == null) result = fallback?.isCountdownSpritePixel(step) ?? false;
        return result;
      case GO:
        var result = _data.assets.countdownGo?.isPixel;
        if (result == null) result = fallback?.isCountdownSpritePixel(step) ?? false;
        return result;
      default:
        return false;
    }
  }

  public function getCountdownSpriteOffsets(step:Countdown.CountdownStep):Array<Float>
  {
    switch (step)
    {
      case THREE:
        var result = _data.assets.countdownThree?.offsets;
        if (result == null) result = fallback?.getCountdownSpriteOffsets(step) ?? [0, 0];
        return result;
      case TWO:
        var result = _data.assets.countdownTwo?.offsets;
        if (result == null) result = fallback?.getCountdownSpriteOffsets(step) ?? [0, 0];
        return result;
      case ONE:
        var result = _data.assets.countdownOne?.offsets;
        if (result == null) result = fallback?.getCountdownSpriteOffsets(step) ?? [0, 0];
        return result;
      case GO:
        var result = _data.assets.countdownGo?.offsets;
        if (result == null) result = fallback?.getCountdownSpriteOffsets(step) ?? [0, 0];
        return result;
      default:
        return [0, 0];
    }
  }

  public function getCountdownSoundPath(step:Countdown.CountdownStep):Null<AssetPath>
  {
    // TODO: figure out why ?. didn't work here
    var rawPath:Null<String> = switch (step)
    {
      case Countdown.CountdownStep.THREE:
        _data.assets.countdownThree?.data?.audioPath;
      case Countdown.CountdownStep.TWO:
        _data.assets.countdownTwo?.data?.audioPath;
      case Countdown.CountdownStep.ONE:
        _data.assets.countdownOne?.data?.audioPath;
      case Countdown.CountdownStep.GO:
        _data.assets.countdownGo?.data?.audioPath;
      default:
        null;
    }

    if (rawPath == null || StringTools.isBlank(rawPath))
    {
      return fallback?.getCountdownSoundPath(step);
    }

    var path:AssetPath = buildAssetPathByString(rawPath, Constants.EXT_SOUND);
    if (path.exists()) return path;

    return null;
  }

  public function buildJudgementSprite(rating:String):Null<FunkinSprite>
  {
    var result = new FunkinSprite();

    switch (rating)
    {
      case "sick":
        if (_data.assets.judgementSick == null) return fallback?.buildJudgementSprite(rating);
        var assetPath = buildJudgementSpritePath(rating);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.judgementSick?.scale ?? 1.0;
        result.scale.y = _data.assets.judgementSick?.scale ?? 1.0;
      case "good":
        if (_data.assets.judgementGood == null) return fallback?.buildJudgementSprite(rating);
        var assetPath = buildJudgementSpritePath(rating);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.judgementGood?.scale ?? 1.0;
        result.scale.y = _data.assets.judgementGood?.scale ?? 1.0;
      case "bad":
        if (_data.assets.judgementBad == null) return fallback?.buildJudgementSprite(rating);
        var assetPath = buildJudgementSpritePath(rating);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.judgementBad?.scale ?? 1.0;
        result.scale.y = _data.assets.judgementBad?.scale ?? 1.0;
      case "shit":
        if (_data.assets.judgementShit == null) return fallback?.buildJudgementSprite(rating);
        var assetPath = buildJudgementSpritePath(rating);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.judgementShit?.scale ?? 1.0;
        result.scale.y = _data.assets.judgementShit?.scale ?? 1.0;
      default:
        return null;
    }

    result.scrollFactor.set(0.2, 0.2);
    var isPixel = isJudgementSpritePixel(rating);
    result.antialiasing = !isPixel;
    result.pixelPerfectRender = isPixel;
    result.pixelPerfectPosition = isPixel;
    result.updateHitbox();

    return result;
  }

  public function isJudgementSpritePixel(rating:String):Bool
  {
    switch (rating)
    {
      case "sick":
        var result = _data.assets.judgementSick?.isPixel;
        if (result == null) result = fallback?.isJudgementSpritePixel(rating) ?? false;
        return result;
      case "good":
        var result = _data.assets.judgementGood?.isPixel;
        if (result == null) result = fallback?.isJudgementSpritePixel(rating) ?? false;
        return result;
      case "bad":
        var result = _data.assets.judgementBad?.isPixel;
        if (result == null) result = fallback?.isJudgementSpritePixel(rating) ?? false;
        return result;
      case "shit":
        var result = _data.assets.judgementShit?.isPixel;
        if (result == null) result = fallback?.isJudgementSpritePixel(rating) ?? false;
        return result;
      default:
        return false;
    }
  }

  public function buildJudgementSpritePath(rating:String):Null<AssetPath>
  {
    var basePath:Null<String> = null;

    switch (rating)
    {
      case "sick":
        basePath = _data.assets.judgementSick?.assetPath;
      case "good":
        basePath = _data.assets.judgementGood?.assetPath;
      case "bad":
        basePath = _data.assets.judgementBad?.assetPath;
      case "shit":
        basePath = _data.assets.judgementShit?.assetPath;
      default:
        basePath = null;
    }

    if (basePath == null || StringTools.isBlank(basePath))
    {
      return fallback?.buildJudgementSpritePath(rating);
    }

    var path:AssetPath = buildAssetPathByString(basePath, Constants.EXT_IMAGE);
    if (path.exists()) return path;

    return null;
  }

  public function getJudgementSpriteOffsets(rating:String):Array<Float>
  {
    switch (rating)
    {
      case "sick":
        var result = _data.assets.judgementSick?.offsets;
        if (result == null) result = fallback?.getJudgementSpriteOffsets(rating) ?? [0, 0];
        return result;
      case "good":
        var result = _data.assets.judgementGood?.offsets;
        if (result == null) result = fallback?.getJudgementSpriteOffsets(rating) ?? [0, 0];
        return result;
      case "bad":
        var result = _data.assets.judgementBad?.offsets;
        if (result == null) result = fallback?.getJudgementSpriteOffsets(rating) ?? [0, 0];
        return result;
      case "shit":
        var result = _data.assets.judgementShit?.offsets;
        if (result == null) result = fallback?.getJudgementSpriteOffsets(rating) ?? [0, 0];
        return result;
      default:
        return [0, 0];
    }
  }

  public function buildComboNumSprite(digit:Int):Null<FunkinSprite>
  {
    var result = new FunkinSprite();

    switch (digit)
    {
      case 0:
        if (_data.assets.comboNumber0 == null) return fallback?.buildComboNumSprite(digit);
        var assetPath = buildComboNumSpritePath(digit);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.comboNumber0?.scale ?? 1.0;
        result.scale.y = _data.assets.comboNumber0?.scale ?? 1.0;
      case 1:
        if (_data.assets.comboNumber1 == null) return fallback?.buildComboNumSprite(digit);
        var assetPath = buildComboNumSpritePath(digit);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.comboNumber1?.scale ?? 1.0;
        result.scale.y = _data.assets.comboNumber1?.scale ?? 1.0;
      case 2:
        if (_data.assets.comboNumber2 == null) return fallback?.buildComboNumSprite(digit);
        var assetPath = buildComboNumSpritePath(digit);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.comboNumber2?.scale ?? 1.0;
        result.scale.y = _data.assets.comboNumber2?.scale ?? 1.0;
      case 3:
        if (_data.assets.comboNumber3 == null) return fallback?.buildComboNumSprite(digit);
        var assetPath = buildComboNumSpritePath(digit);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.comboNumber3?.scale ?? 1.0;
        result.scale.y = _data.assets.comboNumber3?.scale ?? 1.0;
      case 4:
        if (_data.assets.comboNumber4 == null) return fallback?.buildComboNumSprite(digit);
        var assetPath = buildComboNumSpritePath(digit);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.comboNumber4?.scale ?? 1.0;
        result.scale.y = _data.assets.comboNumber4?.scale ?? 1.0;
      case 5:
        if (_data.assets.comboNumber5 == null) return fallback?.buildComboNumSprite(digit);
        var assetPath = buildComboNumSpritePath(digit);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.comboNumber5?.scale ?? 1.0;
        result.scale.y = _data.assets.comboNumber5?.scale ?? 1.0;
      case 6:
        if (_data.assets.comboNumber6 == null) return fallback?.buildComboNumSprite(digit);
        var assetPath = buildComboNumSpritePath(digit);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.comboNumber6?.scale ?? 1.0;
        result.scale.y = _data.assets.comboNumber6?.scale ?? 1.0;
      case 7:
        if (_data.assets.comboNumber7 == null) return fallback?.buildComboNumSprite(digit);
        var assetPath = buildComboNumSpritePath(digit);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.comboNumber7?.scale ?? 1.0;
        result.scale.y = _data.assets.comboNumber7?.scale ?? 1.0;
      case 8:
        if (_data.assets.comboNumber8 == null) return fallback?.buildComboNumSprite(digit);
        var assetPath = buildComboNumSpritePath(digit);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.comboNumber8?.scale ?? 1.0;
        result.scale.y = _data.assets.comboNumber8?.scale ?? 1.0;
      case 9:
        if (_data.assets.comboNumber9 == null) return fallback?.buildComboNumSprite(digit);
        var assetPath = buildComboNumSpritePath(digit);
        if (assetPath == null) return null;
        result.loadGraphic(Assets.getFlxGraphic(assetPath));
        result.scale.x = _data.assets.comboNumber9?.scale ?? 1.0;
        result.scale.y = _data.assets.comboNumber9?.scale ?? 1.0;
      default:
        return null;
    }

    var isPixel = isComboNumSpritePixel(digit);
    result.antialiasing = !isPixel;
    result.pixelPerfectRender = isPixel;
    result.pixelPerfectPosition = isPixel;
    result.updateHitbox();

    return result;
  }

  public function isComboNumSpritePixel(digit:Int):Bool
  {
    switch (digit)
    {
      case 0:
        var result = _data.assets.comboNumber0?.isPixel;
        if (result == null) result = fallback?.isComboNumSpritePixel(digit) ?? false;
        return result;
      case 1:
        var result = _data.assets.comboNumber1?.isPixel;
        if (result == null) result = fallback?.isComboNumSpritePixel(digit) ?? false;
        return result;
      case 2:
        var result = _data.assets.comboNumber2?.isPixel;
        if (result == null) result = fallback?.isComboNumSpritePixel(digit) ?? false;
        return result;
      case 3:
        var result = _data.assets.comboNumber3?.isPixel;
        if (result == null) result = fallback?.isComboNumSpritePixel(digit) ?? false;
        return result;
      case 4:
        var result = _data.assets.comboNumber4?.isPixel;
        if (result == null) result = fallback?.isComboNumSpritePixel(digit) ?? false;
        return result;
      case 5:
        var result = _data.assets.comboNumber5?.isPixel;
        if (result == null) result = fallback?.isComboNumSpritePixel(digit) ?? false;
        return result;
      case 6:
        var result = _data.assets.comboNumber6?.isPixel;
        if (result == null) result = fallback?.isComboNumSpritePixel(digit) ?? false;
        return result;
      case 7:
        var result = _data.assets.comboNumber7?.isPixel;
        if (result == null) result = fallback?.isComboNumSpritePixel(digit) ?? false;
        return result;
      case 8:
        var result = _data.assets.comboNumber8?.isPixel;
        if (result == null) result = fallback?.isComboNumSpritePixel(digit) ?? false;
        return result;
      case 9:
        var result = _data.assets.comboNumber9?.isPixel;
        if (result == null) result = fallback?.isComboNumSpritePixel(digit) ?? false;
        return result;
      default:
        return false;
    }
  }

  public function buildComboNumSpritePath(digit:Int):Null<AssetPath>
  {
    var basePath:Null<String> = switch (digit)
    {
      case 0:
        _data.assets.comboNumber0?.assetPath;
      case 1:
        _data.assets.comboNumber1?.assetPath;
      case 2:
        _data.assets.comboNumber2?.assetPath;
      case 3:
        _data.assets.comboNumber3?.assetPath;
      case 4:
        _data.assets.comboNumber4?.assetPath;
      case 5:
        _data.assets.comboNumber5?.assetPath;
      case 6:
        _data.assets.comboNumber6?.assetPath;
      case 7:
        _data.assets.comboNumber7?.assetPath;
      case 8:
        _data.assets.comboNumber8?.assetPath;
      case 9:
        _data.assets.comboNumber9?.assetPath;
      default:
        null;
    }

    if (basePath == null || StringTools.isBlank(basePath))
    {
      return fallback?.buildComboNumSpritePath(digit);
    }

    var path:AssetPath = buildAssetPathByString(basePath, Constants.EXT_IMAGE);
    if (path.exists()) return path;

    return null;
  }

  public function getComboNumSpriteOffsets(digit:Int):Array<Float>
  {
    switch (digit)
    {
      case 0:
        var result = _data.assets.comboNumber0?.offsets;
        if (result == null) result = fallback?.getComboNumSpriteOffsets(digit) ?? [0, 0];
        return result;
      case 1:
        var result = _data.assets.comboNumber1?.offsets;
        if (result == null) result = fallback?.getComboNumSpriteOffsets(digit) ?? [0, 0];
        return result;
      case 2:
        var result = _data.assets.comboNumber2?.offsets;
        if (result == null) result = fallback?.getComboNumSpriteOffsets(digit) ?? [0, 0];
        return result;
      case 3:
        var result = _data.assets.comboNumber3?.offsets;
        if (result == null) result = fallback?.getComboNumSpriteOffsets(digit) ?? [0, 0];
        return result;
      case 4:
        var result = _data.assets.comboNumber4?.offsets;
        if (result == null) result = fallback?.getComboNumSpriteOffsets(digit) ?? [0, 0];
        return result;
      case 5:
        var result = _data.assets.comboNumber5?.offsets;
        if (result == null) result = fallback?.getComboNumSpriteOffsets(digit) ?? [0, 0];
        return result;
      case 6:
        var result = _data.assets.comboNumber6?.offsets;
        if (result == null) result = fallback?.getComboNumSpriteOffsets(digit) ?? [0, 0];
        return result;
      case 7:
        var result = _data.assets.comboNumber7?.offsets;
        if (result == null) result = fallback?.getComboNumSpriteOffsets(digit) ?? [0, 0];
        return result;
      case 8:
        var result = _data.assets.comboNumber8?.offsets;
        if (result == null) result = fallback?.getComboNumSpriteOffsets(digit) ?? [0, 0];
        return result;
      case 9:
        var result = _data.assets.comboNumber9?.offsets;
        if (result == null) result = fallback?.getComboNumSpriteOffsets(digit) ?? [0, 0];
        return result;
      default:
        return [0, 0];
    }
  }

  public function buildSplashSprite(target:NoteSplash):Void
  {
    var atlas:Null<FlxAtlasFrames> = buildSplashFrames(false);

    if (atlas == null)
    {
      throw 'Could not load spritesheet for note style: $id';
    }
    target.frames = atlas;
    target.antialiasing = !isSplashPixel();

    buildSplashAnimations(target);

    target.splashFramerate = getSplashFramerate();
    target.splashFramerateVariance = getSplashFramerateVariance();
    target.alpha = getSplashAlpha();
    target.blend = getSplashBlendMode();

    var scale = getSplashScale();
    target.scale.set(scale, scale);
    target.updateHitbox();
  }

  var splashFrames:Null<FlxAtlasFrames> = null;

  function buildSplashFrames(force:Bool = false):Null<FlxAtlasFrames>
  {
    var splashAssetPath:Null<AssetPath> = getSplashAssetPath();
    if (splashAssetPath == null)
    {
      trace(' NOTE STYLE '.bg_note_up().bold() + '  WARNING '.warning() + 'Note Splash asset path not found: ${id}');
      return null;
    }

    if (!Assets.isFlxGraphicCached(splashAssetPath))
    {
      trace(' NOTE STYLE '.bg_note_up().bold() + '  WARNING '.warning() + 'Note Splash texture not cached: ${splashAssetPath.toString()}');
    }

    @:nullSafety(Off)
    {
      if (splashFrames?.parent?.isDestroyed ?? true) splashFrames = null;
    }

    if (splashFrames != null && !force) return splashFrames;

    splashFrames = Assets.getSparrowAtlas(splashAssetPath);
    if (splashFrames == null)
    {
      throw 'Could not load notesplash frames for note style: $id';
    }
    splashFrames.parent.persist = true;
    return splashFrames;
  }

  public function getSplashAssetPath(raw:Bool = false):Null<AssetPath>
  {
    var rawPath:Null<String> = _data?.assets?.noteSplash?.assetPath;
    if (rawPath == null || StringTools.isBlank(rawPath))
    {
      return fallback?.getSplashAssetPath();
    }

    var path:AssetPath = buildAssetPathByString(rawPath, Constants.EXT_IMAGE);
    if (path.exists()) return path;

    return null;
  }

  function buildSplashAnimations(target:NoteSplash):Void
  {
    final addSplashAnim:NoteDirection->Void = function(dir:NoteDirection)
    {
      var animData:Null<Array<AnimationData>> = fetchSplashAnimationData(dir);
      if (animData != null)
      {
        for (anim in animData) FlxAnimationUtil.addAtlasAnimation(target, anim);
      }
    };

    addSplashAnim(LEFT);
    addSplashAnim(RIGHT);
    addSplashAnim(UP);
    addSplashAnim(DOWN);
  }

  public function isSplashAnimated():Bool
  {
    return _data?.assets?.noteSplash?.animated ?? fallback?.isSplashAnimated() ?? false;
  }

  public function isSplashPixel():Bool
  {
    return _data?.assets?.noteSplash?.isPixel ?? fallback?.isSplashPixel() ?? false;
  }

  public function getSplashAlpha():Float
  {
    return _data?.assets?.noteSplash?.alpha ?? fallback?.getSplashAlpha() ?? 1.0;
  }

  public function getSplashBlendMode():String
  {
    return _data?.assets?.noteSplash?.data?.blendMode ?? fallback?.getSplashBlendMode() ?? "normal";
  }

  public function getSplashScale():Float
  {
    return _data?.assets?.noteSplash?.scale ?? fallback?.getSplashScale() ?? 1.0;
  }

  function fetchSplashAnimationData(dir:NoteDirection):Null<Array<AnimationData>>
  {
    var result:Null<Array<AnimationData>> = switch (dir)
    {
      case LEFT:
        _data.assets?.noteSplash?.data?.leftSplashes?.toNamedArray("splashLEFT");
      case DOWN:
        _data.assets?.noteSplash?.data?.downSplashes?.toNamedArray("splashDOWN");
      case UP:
        _data.assets?.noteSplash?.data?.upSplashes?.toNamedArray("splashUP");
      case RIGHT:
        _data.assets?.noteSplash?.data?.rightSplashes?.toNamedArray("splashRIGHT");
    };
    return result ?? fallback?.fetchSplashAnimationData(dir);
  }

  public function getSplashOffsets():Array<Float>
  {
    return _data?.assets?.noteSplash?.offsets ?? fallback?.getSplashOffsets() ?? [0.0, 0.0];
  }

  public function getSplashFramerate():Int
  {
    return _data?.assets?.noteSplash?.data?.framerateDefault ?? fallback?.getSplashFramerate() ?? 24;
  }

  public function getSplashFramerateVariance():Int
  {
    return _data?.assets?.noteSplash?.data?.framerateVariance ?? fallback?.getSplashFramerateVariance() ?? 2;
  }

  public function buildHoldCoverSprite(target:NoteHoldCover):Void
  {
    // NoteHoldCover has "glow" and "sparks". Right now it only implements "glow"
    // but "sparks" I believe is meant to be used for the ending of the hold note
    var glowAtlas:Null<FlxFramesCollection> = buildHoldCoverFrames(false);
    if (glowAtlas == null)
    {
      if (!isHoldNoteCoverEnabled())
      {
        target.visible = false;
        return;
      }
      throw 'Could not load hold cover spritesheet for note style: $id';
    }
    target.glow.frames = glowAtlas;

    target.antialiasing = !isHoldCoverPixel();
    target.glow.antialiasing = !isHoldCoverPixel();

    var scale:Float = getHoldCoverScale();
    target.scale.set(scale, scale);
    target.updateHitbox();
    target.glow.updateHitbox();

    buildHoldCoverAnimations(target);
  }

  // we use FlxFramesCollection here so we can combine em into one atlas later
  var holdCoverFrames:Null<FlxFramesCollection> = null;

  function buildHoldCoverFrames(force:Bool = false):Null<FlxFramesCollection>
  {
    // If the hold cover frames got unloaded, ensure they get reloaded.
    if (holdCoverFrames?.parent?.isDestroyed ?? true) holdCoverFrames = null;

    // If the hold cover frames are already loaded, just use those.
    if (holdCoverFrames != null && !force) return holdCoverFrames;

    for (direction in Strumline.DIRECTIONS)
    {
      // We make a FlxFramesCollection here so we can combine em into one atlas later
      var atlas:Null<FlxFramesCollection> = buildHoldCoverFrameForDirection(direction);
      if (holdCoverFrames == null) holdCoverFrames = atlas;
      else if (atlas != null) holdCoverFrames = FlxAnimationUtil.combineFramesCollections(holdCoverFrames, atlas);
    }
    return holdCoverFrames;
  }

  function buildHoldCoverFrameForDirection(direction:NoteDirection):Null<FlxFramesCollection>
  {
    var directionData = switch (direction)
    {
      case LEFT:
        _data.assets?.holdNoteCover?.data?.left;
      case DOWN:
        _data.assets?.holdNoteCover?.data?.down;
      case UP:
        _data.assets?.holdNoteCover?.data?.up;
      case RIGHT:
        _data.assets?.holdNoteCover?.data?.right;
    };

    if (directionData == null) return fallback?.buildHoldCoverFrameForDirection(direction);

    var holdCoverAssetPath:Null<AssetPath> = getHoldCoverDirectionAssetPath(direction) ?? fallback?.getHoldCoverDirectionAssetPath(direction);
    if (holdCoverAssetPath == null)
    {
      trace(' NOTE STYLE '.bg_note_up().bold() + '   WARNING '.warning() + 'Hold Note Cover asset path not found: ${id}');
      return null;
    }

    if (!Assets.isFlxGraphicCached(holdCoverAssetPath))
    {
      trace(' NOTE STYLE '.bg_note_up().bold() + '  WARNING '.warning() + 'Hold Note Cover texture not cached: ${holdCoverAssetPath}');
    }

    var atlas:FlxFramesCollection = Assets.getSparrowAtlas(holdCoverAssetPath);
    if (atlas == null) return null;

    atlas.parent.persist = true;

    return atlas;
  }

  function buildHoldCoverAnimations(target:NoteHoldCover):Void
  {
    for (direction in Strumline.DIRECTIONS)
    {
      var animData:Null<Array<AnimationData>> = fetchHoldCoverAnimationData(direction);
      if (animData != null && animData.length > 0)
      {
        // this entry is the base animation that plays ("holdCover$noteColor" animation), which we want to loop
        if (animData.length > 1) animData[1].looped = true;
        FlxAnimationUtil.addAtlasAnimations(target.glow, animData);
      }
    }
  }

  function fetchHoldCoverAnimationData(dir:NoteDirection):Null<Array<AnimationData>>
  {
    var noteColor:String = dir.colorName.toTitleCase();
    var result:Array<Null<AnimationData>> = switch (dir)
    {
      case LEFT:
        [
          _data.assets?.holdNoteCover?.data?.left?.start?.toNamed('holdCoverStart$noteColor'),
          _data.assets?.holdNoteCover?.data?.left?.hold?.toNamed('holdCover$noteColor'),
          _data.assets?.holdNoteCover?.data?.left?.end?.toNamed('holdCoverEnd$noteColor'),
        ];
      case DOWN:
        [
          _data.assets?.holdNoteCover?.data?.down?.start?.toNamed('holdCoverStart$noteColor'),
          _data.assets?.holdNoteCover?.data?.down?.hold?.toNamed('holdCover$noteColor'),
          _data.assets?.holdNoteCover?.data?.down?.end?.toNamed('holdCoverEnd$noteColor'),
        ];
      case UP:
        [
          _data.assets?.holdNoteCover?.data?.up?.start?.toNamed('holdCoverStart$noteColor'),
          _data.assets?.holdNoteCover?.data?.up?.hold?.toNamed('holdCover$noteColor'),
          _data.assets?.holdNoteCover?.data?.up?.end?.toNamed('holdCoverEnd$noteColor'),
        ];
      case RIGHT:
        [
          _data.assets?.holdNoteCover?.data?.right?.start?.toNamed('holdCoverStart$noteColor'),
          _data.assets?.holdNoteCover?.data?.right?.hold?.toNamed('holdCover$noteColor'),
          _data.assets?.holdNoteCover?.data?.right?.end?.toNamed('holdCoverEnd$noteColor'),
        ];
      default:
        [];
    };

    // New variable so we can change the type.
    var filteredResult:Array<AnimationData> = thx.Arrays.filterNull(result);

    if (filteredResult.length == 0) return fallback?.fetchHoldCoverAnimationData(dir) ?? [];

    return filteredResult;
  }

  // fallbacks:
  // assetPath for a direction -> root assetpath -> fallback assetpath for direction -> fallback root assetpath
  // `direction` here is required, however it only is used for fallback purposes

  function getHoldCoverRootAssetPath(direction:NoteDirection):Null<AssetPath>
  {
    var rawPath:Null<String> = _data?.assets?.holdNoteCover?.assetPath;
    if (rawPath == null || StringTools.isBlank(rawPath))
    {
      return fallback?.getHoldCoverRootAssetPath(direction);
    }

    var path:AssetPath = buildAssetPathByString(rawPath, Constants.EXT_IMAGE);
    if (path.exists()) return path;

    return null;
  }

  public function getHoldCoverDirectionAssetPath(direction:NoteDirection):Null<AssetPath>
  {
    var rawPath:Null<String> = switch (direction)
    {
      case LEFT:
        _data?.assets?.holdNoteCover?.data?.left?.assetPath;
      case DOWN:
        _data?.assets?.holdNoteCover?.data?.down?.assetPath;
      case UP:
        _data?.assets?.holdNoteCover?.data?.up?.assetPath;
      case RIGHT:
        _data?.assets?.holdNoteCover?.data?.right?.assetPath;
    };

    // we don't want to fallback directly just yet, we want to check our root assetpath first
    if (rawPath == null || StringTools.isBlank(rawPath)) return getHoldCoverRootAssetPath(direction);

    var path:AssetPath = buildAssetPathByString(rawPath, Constants.EXT_IMAGE);
    if (path.exists()) return path;

    return null;
  }

  public function getHoldCoverOffsets():Array<Float>
  {
    return _data?.assets?.holdNoteCover?.offsets ?? fallback?.getHoldCoverOffsets() ?? [0.0, 0.0];
  }

  public function isHoldCoverPixel():Bool
  {
    return _data.assets.holdNoteCover?.isPixel ?? fallback?.isHoldCoverPixel() ?? false;
  }

  public function getHoldCoverScale():Float
  {
    return _data.assets.holdNoteCover?.scale ?? fallback?.getHoldCoverScale() ?? 1.0;
  }

  public function destroy():Void
  {
  }

  public function toString():String
  {
    return 'NoteStyle($id)';
  }

  static function _fetchData(id:String):NoteStyleData
  {
    var result = NoteStyleRegistry.instance.parseEntryDataWithMigration(id, NoteStyleRegistry.instance.fetchEntryVersion(id));

    if (result == null)
    {
      throw 'Could not parse note style data for id: $id';
    }
    else
    {
      return result;
    }
  }

  public function onScriptEvent(event:ScriptEvent)
  {
  }

  public function onCreate(event:ScriptEvent)
  {
  }

  public function onDestroy(event:ScriptEvent)
  {
  }

  public function onUpdate(event:UpdateScriptEvent)
  {
  }

  public function onStepHit(event:SongTimeScriptEvent)
  {
  }

  public function onBeatHit(event:SongTimeScriptEvent)
  {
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

  public function onCountdownStart(event:CountdownScriptEvent)
  {
  }

  public function onCountdownStep(event:CountdownScriptEvent)
  {
  }

  public function onCountdownEnd(event:CountdownScriptEvent)
  {
  }

  public function onSongLoaded(event:SongLoadScriptEvent)
  {
  }

  public function onSongRetry(event:SongRetryEvent)
  {
  }
}
