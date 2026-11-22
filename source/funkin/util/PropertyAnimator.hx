package funkin.util;

import flixel.FlxBasic;
import flixel.FlxG;
import flixel.tweens.FlxEase;
import flixel.util.typeLimit.OneOfTwo;

/**
 * Something something animatyes properties
 */
class PropertyAnimator extends FlxBasic
{
  public var object(default, set):Dynamic = null;
  public var onFinish:Null<() -> Void> = null;
  public var curAnim(default, null):Null<String> = null;
  public var curFrame(get, set):Int;
  public var paused:Bool = false;
  public var finished(default, null):Bool = true;
  public var timeScale:Float = 1.0;
  public var curAnimInfo(get, never):Null<AnimationInfo>;

  final _anims = new Map<String, PropertyAnimation>();
  final _bindings = new Map<String, PropertyBinding>();
  final _tweens:Array<PropertyTween> = [];
  var _cur:Null<PropertyAnimation> = null;
  var _curFrame:Int = 0;
  var _frameTimer:Float = 0;
  var _destroyed:Bool = false;

  public function new(?object:Dynamic)
  {
    super();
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

  public function addProperty(name:String, property:String, values:Array<PropertyValue>, offset:Float = 0):Void
  {
    var anim = _anims.get(name);
    if (anim == null)
    {
      trace('PropertyAnimator: cannot add "$property", animation "$name" does not exist.');
      return;
    }

    if (anim.getTrack(property) != null)
    {
      trace('PropertyAnimator: animation "$name" already has values for "$property".');
      return;
    }

    var binding = getBinding(property);
    anim.addTrack(new PropertyTrack(binding, expandValues(anim, binding, values), offset));
  }

  /**
   * Adds a property to an animation by generating "frames" values from "from" to "to".
   * The first frame is exactly "from" and the last frame is exactly "to".
   * So, if one puts "frames" as 10, it will take 10 steps going from 1 to 5, as an example.
   *
   * @param name The animation to add the property to.
   * @param property The property path
   * @param from Start value.
   * @param to End value.
   * @param frames How many frames to generate.
   * @param ease Optional ease, applied across the frames.
   * @param offset Offset added to every value.
   */
  public function addPropertyTween(name:String, property:String, from:Float, to:Float, frames:Int, ?ease:Float->Float, offset:Float = 0):Void
  {
    addProperty(name, property, [{
      from: from,
      to: to,
      duration: frames,
      ease: ease
    }], offset);
  }

  /**
   * Adds a property to an animation that goes from "from" to "to" over "duration" seconds,
   * stepping at "fps" frames per second.
   *
   * The frames are generated to match the animation's own framerate, so the property can step
   * at a different rate than the animation (e.g. a 60fps animation with a property that moves at 12fps).
   * If "fps" matches the animation's framerate, every animation frame is a new step.
   *
   * So, if "fps" is 24, and "duration" is 0.5s. Going from 1 to 5 will be "animated" in 24 fps, but still take 0.5s.
   *
   * @param name The animation to add the property to.
   * @param property The property path
   * @param from Start value.
   * @param to End value.
   * @param duration How long the change takes, in seconds.
   * @param fps The FPS to progress.
   * @param ease Optional ease, applied across the frames.
   * @param offset Offset added to every value.
   */
  public function addPropertyTweenFPS(name:String, property:String, from:Float, to:Float, duration:Float, fps:Int, ?ease:Float->Float, offset:Float = 0):Void
  {
    var anim = _anims.get(name);
    if (anim == null)
    {
      trace('PropertyAnimator: cannot add "$property", animation "$name" does not exist.');
      return;
    }

    if (anim.frameRate <= 0)
    {
      trace('PropertyAnimator: cannot add "$property" to "$name", the animation framerate must be above 0.');
      return;
    }

    var frames = duration <= 0 ? 1 : Math.round(duration * anim.frameRate) + 1;
    addProperty(name, property, [{
      from: from,
      to: to,
      duration: frames,
      ease: ease,
      fps: fps
    }], offset);
  }

  /**
   * Helper
   */
  function expandValues(anim:PropertyAnimation, binding:PropertyBinding, input:Array<PropertyValue>):Array<Dynamic>
  {
    var out:Array<Dynamic> = [];
    var last:Null<Float> = null;

    for (entry in input)
    {
      var raw:Dynamic = entry;
      if (raw == null)
      {
        out.push(null);
      }
      else if (Std.isOfType(raw, Float))
      {
        out.push(raw);
        last = raw;
      }
      else if (isSegment(raw))
      {
        last = expandSegment(anim, binding, raw, last, out);
      }
      else
      {
        out.push(raw);
      }
    }

    return out;
  }

  /**
   *
   */
  function expandSegment(anim:PropertyAnimation, binding:PropertyBinding, seg:PropertySegment, last:Null<Float>, out:Array<Dynamic>):Null<Float>
  {
    var frames:Int = seg.duration;
    if (frames < 1)
    {
      trace('PropertyAnimator: skipped a segment for "${binding.path}" in "${anim.name}", duration must be longer than one');
      return last;
    }

    var ease:Float->Float = seg.ease ?? FlxEase.linear;
    var fps:Int = seg.fps ?? 0;
    var hasFrom = seg.from != null;
    var from:Float = hasFrom ? seg.from : (last ?? binding.defaultNumber());

    var first = hasFrom ? 0 : 1;
    var steps = hasFrom ? frames - 1 : frames;
    var stepped = fps > 0 && anim.frameRate > 0;
    var round = seg.round == true;

    for (i in 0...frames)
    {
      var k = first + i;
      var p:Float = steps <= 0 ? 1.0 : (stepped ? PropertyTween.progressAt(k / anim.frameRate, steps / anim.frameRate, fps) : k / steps);
      var v = MathUtil.lerp(from, seg.to, ease(p));
      out.push(round ? Math.round(v) : v);
    }

    return seg.to;
  }

  static function isSegment(value:Dynamic):Bool return Reflect.isObject(value) && Reflect.hasField(value, 'to') && Reflect.hasField(value, 'duration');

  /**
   * Tweens a property right away, independent of the animations.
   * Respects "timeScale", and stops when the animator is destroyed.
   *
   * Starting a tween on a property that already has a tween cancels the old one.
   * If the current animation also animates this property, that track is interrupted.
   *
   * So basically just a FlxTween but with a fps param.
   *
   * @param property The property path
   * @param to End value.
   * @param duration How long the change takes, in seconds.
   * @param fps The FPS to progress.
   * @param ease Optional ease, applied across the frames.
   * @param from Optional Start value.
   * @param onComplete Optional callback when the tween finishes.
   * @return The tween
   */
  public function tween(property:String, to:Float, duration:Float, fps:Int = 0, ?ease:Float->Float, ?from:Float, ?onComplete:() -> Void):PropertyTween
  {
    var binding = getBinding(property);

    cancelTween(property);
    var track = _cur?.getTrack(property);
    if (track != null) track.enabled = false;

    var start:Float = from ?? {
      var current:Dynamic = Reflect.getProperty(binding.target, binding.field);
      current == null ? 0.0 : (current : Float);
    };

    var t = new PropertyTween(binding, start, to, duration, fps, ease ?? FlxEase.linear);
    t.onComplete = onComplete;
    _tweens.push(t);
    return t;
  }

  /**
   * Cancels a running tween on a property, without calling onComplete.
   * @param property The property path.
   */
  public function cancelTween(property:String):Void
  {
    for (t in _tweens) if (t.binding.path == property) t.cancel();
  }

  /**
   * Cancels every running tween, without calling onComplete.
   */
  public function cancelAllTweens():Void
  {
    for (t in _tweens) t.cancel();
  }

  /**
   * Checks if the property given is tweening
   * @param property The property path.
   * @return Is property tweening
   */
  public function isTweening(property:String):Bool
  {
    for (t in _tweens) if (!t.finished && t.binding.path == property) return true;
    return false;
  }

  /**
   * Return true if this property animator has an animation with the given name.
   * @param name The name of the animation to check.
   * @return Whether the animatione exists.
   */
  public inline function hasAnimation(name:String):Bool return _anims.exists(name);

  public function getAnimationInfo(animationName:String):Null<AnimationInfo>
  {
    var anim = _anims.get(animationName);
    return anim == null ? null : anim.getInfo();
  }

  public function playAnimation(name:String, restoreDefaults:Bool = false, startFrame:Int = 0):Void
  {
    var anim = _anims.get(name);
    if (anim == null)
    {
      trace('PropertyAnimator: animation "$name" does not exist.');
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
      trace('PropertyAnimator: animation "$animName" does not exist.');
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

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (_destroyed) return;

    var dt = elapsed * timeScale;
    updateAnimation(dt);
    updateTweens(dt);
  }

  function updateAnimation(dt:Float):Void
  {
    if (_cur == null || paused || finished) return;

    var anim = _cur;
    var lastFrame = anim.numFrames - 1;

    if (!anim.looped && _curFrame >= lastFrame)
    {
      complete();
      return;
    }

    var duration = anim.frameDuration;
    if (duration <= 0) return;

    _frameTimer += dt;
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

  /**
   * Updates the tweens
   * @param dt Delta
   */
  function updateTweens(dt:Float):Void
  {
    if (_tweens.length == 0) return;

    var completed:Array<PropertyTween> = null;
    var i = 0;
    while (i < _tweens.length)
    {
      var t = _tweens[i];
      if (!t.finished && t.advance(dt))
      {
        if (completed == null) completed = [];
        completed.push(t);
      }

      if (t.finished) _tweens.splice(i, 1);
      else
        i++;
    }

    if (completed != null) for (t in completed)
    {
      var callback = t.onComplete;
      if (callback != null) callback();
    }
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
      trace('PropertyAnimator: cannot interrupt "$propertyToCancel", the current animation has no such property.');
      return;
    }
    track.enabled = false;
  }

  public function setPropertyOffset(animName:String, propertyToFind:String, offset:Float):Void
  {
    var track = _anims.get(animName)?.findTrack(propertyToFind);
    if (track == null)
    {
      trace('PropertyAnimator: cannot offset "$propertyToFind", animation "$animName" has no such property.');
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

  override public function destroy():Void
  {
    if (_destroyed) return;
    _destroyed = true;

    stop();
    cancelAllTweens();
    _tweens.resize(0);
    onFinish = null;
    _anims.clear();
    _bindings.clear();
    _cur = null;
    curAnim = null;
    object = null;

    super.destroy();
  }

  function get_curAnimInfo():Null<AnimationInfo>
  {
    return _cur == null ? null : _cur.getInfo();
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

  public function getInfo():AnimationInfo
  {
    return {
      framerate: Math.round(frameRate),
      length: numFrames,
      loop: looped
    };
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

class PropertyTween
{
  public final binding:PropertyBinding;
  public final from:Float;
  public final to:Float;
  public final duration:Float;
  public final fps:Int;
  public final ease:Float->Float;
  public var onComplete:Null<() -> Void> = null;
  public var paused:Bool = false;
  public var time(default, null):Float = 0;
  public var finished(default, null):Bool = false;

  public function new(binding:PropertyBinding, from:Float, to:Float, duration:Float, fps:Int, ease:Float->Float)
  {
    this.binding = binding;
    this.from = from;
    this.to = to;
    this.duration = duration;
    this.fps = fps;
    this.ease = ease;
    applyValue();
  }

  public inline function cancel():Void finished = true;

  @:allow(funkin.util.PropertyAnimator)
  function advance(dt:Float):Bool
  {
    if (finished || paused) return false;

    time += dt;
    applyValue();

    if (time >= duration)
    {
      finished = true;
      return true;
    }
    return false;
  }

  inline function applyValue():Void
  {
    binding.set(MathUtil.lerp(from, to, ease(progressAt(time, duration, fps))));
  }

  public static function progressAt(time:Float, duration:Float, fps:Int):Float
  {
    if (duration <= 0 || time >= duration) return 1;
    if (time <= 0) return 0;

    var t = fps > 0 ? Math.floor(time * fps + 1e-9) / fps : time;
    return t >= duration ? 1 : t / duration;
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

  public function defaultNumber():Float
  {
    return Std.isOfType(defaultValue, Float) ? (defaultValue : Float) : 0.0;
  }
}

typedef AnimationInfo =
{
  framerate:Int,
  length:Int,
  loop:Bool
}

typedef PropertyValue = OneOfTwo<PropertySegment, Dynamic>;

typedef PropertySegment =
{
  var ?from:Float;
  var to:Float;
  var duration:Int;
  var ?ease:Float->Float;
  var ?fps:Int;
  var ?round:Bool;
}
