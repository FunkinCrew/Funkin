package funkin.util;

import flixel.FlxG;
import flixel.util.FlxDestroyUtil.IFlxDestroyable;

/**
 * Something something animatyes properties
 */
class PropertyAnimator implements IFlxDestroyable
{
  public var object(default, set):Dynamic = null;
  public var onFinish:Null<() -> Void> = null;
  public var curAnim(default, null):Null<String> = null;
  public var curFrame(get, set):Int;
  public var paused:Bool = false;
  public var finished(default, null):Bool = true;
  public var timeScale:Float = 1.0;

  final _anims = new Map<String, PropertyAnimation>();
  final _bindings = new Map<String, PropertyBinding>();
  var _cur:Null<PropertyAnimation> = null;
  var _curFrame:Int = 0;
  var _frameTimer:Float = 0;
  var _destroyed:Bool = false;

  public function new(?object:Dynamic)
  {
    if (object != null) this.object = object;
  }

  public function addAnimationByName(name:String, framerate:Float, loop:Bool = false, loopPoint:Int = 0):Void
  {
    if (curAnim == name)
    {
      stop();
      _cur = null;
      curAnim = null;
    }

    _anims.set(name, new PropertyAnimation(name, framerate, loop, loopPoint));
  }

  public function addProperty(name:String, property:String, values:Array<Dynamic>, offset:Float = 0):Void
  {
    var anim = _anims.get(name);
    if (anim == null)
    {
      FlxG.log.warn('PropertyAnimator: cannot add "$property", animation "$name" does not exist.');
      return;
    }

    if (anim.getTrack(property) != null)
    {
      FlxG.log.warn('PropertyAnimator: animation "$name" already has values for "$property".');
      return;
    }

    anim.addTrack(new PropertyTrack(getBinding(property), values, offset));
  }

  public inline function hasAnimation(name:String):Bool return _anims.exists(name);

  public function playAnimation(name:String, restoreDefaults:Bool = false, startFrame:Int = 0):Void
  {
    var anim = _anims.get(name);
    if (anim == null)
    {
      FlxG.log.warn('PropertyAnimator: animation "$name" does not exist.');
      return;
    }

    if (restoreDefaults) reset();

    _cur = anim;
    curAnim = name;
    anim.enableAllTracks();
    onFinish = null;
    paused = false;
    finished = anim.numFrames == 0;
    _frameTimer = 0;
    curFrame = startFrame;
  }

  public function play(name:String, force:Bool = false, startFrame:Int = 0):Void
  {
    if (!force && curAnim == name && !finished)
    {
      paused = false;
      return;
    }
    playAnimation(name, false, startFrame);
  }

  public function forceAnimFrame(animName:String, frame:Int):Void
  {
    var anim = _anims.get(animName);
    if (anim == null)
    {
      FlxG.log.warn('PropertyAnimator: animation "$animName" does not exist.');
      return;
    }

    if (anim != _cur)
    {
      _cur = anim;
      curAnim = animName;
    }
    finished = true;
    curFrame = frame;
  }

  public inline function pause():Void paused = true;

  public inline function unpause():Void paused = false;

  public function stop():Void
  {
    finished = true;
    paused = true;
  }

  public function reset():Void
  {
    stop();
    for (binding in _bindings) binding.restoreDefault();
  }

  public inline function resetToDefaults():Void reset();

  public function setDefaultProperties():Void
  {
    for (binding in _bindings) binding.captureDefault();
  }

  public function update(elapsed:Float):Void
  {
    if (_destroyed || _cur == null || paused || finished) return;

    var anim = _cur;
    var lastFrame = anim.numFrames - 1;

    if (!anim.looped && _curFrame >= lastFrame)
    {
      complete();
      return;
    }

    var duration = anim.frameDuration;
    if (duration <= 0) return;

    _frameTimer += elapsed * timeScale;
    if (_frameTimer < duration) return;

    var frame = _curFrame;
    var reachedEnd = false;

    while (_frameTimer >= duration)
    {
      _frameTimer -= duration;

      if (frame < lastFrame)
      {
        frame++;
        if (!anim.looped && frame == lastFrame)
        {
          reachedEnd = true;
          _frameTimer = 0;
          break;
        }
      }
      else if (anim.looped)
      {
        frame = anim.loopPoint < 0 ? 0 : (anim.loopPoint > lastFrame ? lastFrame : anim.loopPoint);
      }
    }

    if (frame != _curFrame) curFrame = frame;

    if (reachedEnd) complete();
  }

  function complete():Void
  {
    finished = true;

    var callback = onFinish;
    if (callback != null) callback();
  }

  public function interruptProperty(propertyToCancel:String):Void
  {
    var track = _cur?.findTrack(propertyToCancel);
    if (track == null)
    {
      FlxG.log.warn('PropertyAnimator: cannot interrupt "$propertyToCancel", the current animation has no such property.');
      return;
    }
    track.enabled = false;
  }

  public function setPropertyOffset(animName:String, propertyToFind:String, offset:Float):Void
  {
    var track = _anims.get(animName)?.findTrack(propertyToFind);
    if (track == null)
    {
      FlxG.log.warn('PropertyAnimator: cannot offset "$propertyToFind", animation "$animName" has no such property.');
      return;
    }
    track.offset = offset;
  }

  function getBinding(path:String):PropertyBinding
  {
    var binding = _bindings.get(path);
    if (binding == null)
    {
      if (object == null) throw 'PropertyAnimator: set `object` before adding properties.';
      binding = new PropertyBinding(object, path);
      binding.captureDefault();
      _bindings.set(path, binding);
    }
    return binding;
  }

  function set_object(value:Dynamic):Dynamic
  {
    object = value;
    if (value != null) for (binding in _bindings) binding.resolve(value);
    return value;
  }

  inline function get_curFrame():Int return _curFrame;

  function set_curFrame(frame:Int):Int
  {
    if (_cur == null || _cur.numFrames == 0) return _curFrame = 0;

    var last = _cur.numFrames - 1;
    _curFrame = frame < 0 ? 0 : (frame > last ? last : frame);
    _cur.apply(_curFrame);
    return _curFrame;
  }

  public function destroy():Void
  {
    if (_destroyed) return;
    _destroyed = true;

    stop();
    onFinish = null;
    _anims.clear();
    _bindings.clear();
    _cur = null;
    curAnim = null;
    object = null;
  }
}

class PropertyAnimation
{
  public final name:String;
  public var frameRate(default, set):Float;
  public var frameDuration(default, null):Float = 0;
  public var looped:Bool;
  public var loopPoint:Int;
  public var numFrames(default, null):Int = 0;
  public final tracks:Array<PropertyTrack> = [];

  public function new(name:String, frameRate:Float, looped:Bool, loopPoint:Int)
  {
    this.name = name;
    this.frameRate = frameRate;
    this.looped = looped;
    this.loopPoint = loopPoint;
  }

  public function getTrack(path:String):Null<PropertyTrack>
  {
    for (track in tracks) if (track.binding.path == path) return track;
    return null;
  }

  public function findTrack(pathOrField:String):Null<PropertyTrack>
  {
    var track = getTrack(pathOrField);
    if (track != null) return track;

    for (t in tracks) if (t.binding.field == pathOrField) return t;
    return null;
  }

  @:allow(funkin.util.PropertyAnimator)
  function addTrack(track:PropertyTrack):Void
  {
    tracks.push(track);
    if (track.length > numFrames) numFrames = track.length;
  }

  @:allow(funkin.util.PropertyAnimator)
  function enableAllTracks():Void
  {
    for (track in tracks) track.enabled = true;
  }

  public inline function apply(frame:Int):Void
  {
    for (track in tracks) track.apply(frame);
  }

  function set_frameRate(value:Float):Float
  {
    frameDuration = value > 0 ? 1 / value : 0;
    return frameRate = value;
  }
}

class PropertyTrack
{
  public final binding:PropertyBinding;
  public final values:Null<Array<Float>>;
  public final rawValues:Null<Array<Dynamic>>;
  public var length(default, null):Int;
  public var offset:Float;
  public var enabled:Bool = true;

  public function new(binding:PropertyBinding, input:Array<Dynamic>, offset:Float)
  {
    this.binding = binding;
    this.offset = offset;
    length = input.length;

    var numeric = true;
    for (v in input)
    {
      if (v != null && !Std.isOfType(v, Float))
      {
        numeric = false;
        break;
      }
    }

    if (numeric)
    {
      values = [for (v in input) v == null ? Math.NaN : (v : Float)];
      rawValues = null;
    }
    else
    {
      values = null;
      rawValues = input.copy();
    }
  }

  public function apply(frame:Int):Void
  {
    if (!enabled || frame >= length) return;

    if (values != null)
    {
      var v = values[frame];
      if (!Math.isNaN(v)) binding.set(v + offset);
    }
    else
    {
      var v:Dynamic = rawValues[frame];
      if (v != null) binding.set(v);
    }
  }
}

class PropertyBinding
{
  public final path:String;
  public var target(default, null):Dynamic;
  public var field(default, null):String;
  public var defaultValue:Dynamic = null;
  public var hasDefault(default, null):Bool = false;

  public function new(root:Dynamic, path:String)
  {
    this.path = path;
    resolve(root);
  }

  public function resolve(root:Dynamic):Void
  {
    var parts = path.split('.');
    field = parts.pop();

    var t:Dynamic = root;
    for (part in parts)
    {
      t = Reflect.getProperty(t, part);
      if (t == null || !Reflect.isObject(t)) throw 'PropertyAnimator: "$part" in "$path" is not an object.';
    }
    target = t;
  }

  public inline function set(value:Dynamic):Void Reflect.setProperty(target, field, value);

  public function captureDefault():Void
  {
    defaultValue = Reflect.getProperty(target, field);
    hasDefault = defaultValue != null;
  }

  public inline function restoreDefault():Void
  {
    if (hasDefault) set(defaultValue);
  }
}
