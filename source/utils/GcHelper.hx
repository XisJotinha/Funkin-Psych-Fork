package utils;

class GcHelper
{
	public static inline var COMPACT_LIMIT_MB:Float = 1024;

	static var enabled:Bool = true;
	static var pauses:Int = 0;
	static var songHold:Bool = false;
	static var inSong:Bool = false;
	static var songMode:String = 'Normal';
	static var checkTimer:Float = 0;

	public static function modeText():String
		return (enabled ? '' : 'off, ') + (pauses > 0 ? 'paused for loading, ' : '') + songMode + (songHold ? ' (holding)' : '');

	public static function setEnabled(on:Bool):Void
	{
		enabled = on;
		apply();
	}

	static inline function apply():Void
	{
		#if cpp
		if(pauses == 0) cpp.vm.Gc.enable(enabled && !songHold);
		#end
	}

	public static function enterSong():Void
	{
		if(inSong) return;
		inSong = true;
		songMode = ClientPrefs.data.songGcMode;
		checkTimer = 0;
		switch(songMode)
		{
			case 'Fewer Collections':
				#if cpp
				cpp.vm.Gc.setTargetFreeSpacePercentage(Std.int(Math.max(400, ClientPrefs.data.gcFreeSpace * 4)));
				#end
			case 'Only When Needed':
				songHold = true;
				apply();
			default:
		}
	}

	public static function leaveSong(collect:Bool = true):Void
	{
		if (!inSong) return;
		inSong = false;
		var mode:String = songMode;
		songMode = 'Normal';
		songHold = false;
		applyFreeSpace();
		apply();
		#if cpp
		if(collect && mode != 'Normal' && enabled && pauses == 0) cpp.vm.Gc.run(false);
		#end
	}

	public static function songTick(elapsed:Float):Void
	{
		if(!songHold) return;
		checkTimer += elapsed;
		if(checkTimer < 0.5) return;
		checkTimer = 0;
		#if cpp
		if(enabled && pauses == 0 && usedMB() > ClientPrefs.data.songGcLimitMB)
		{
			cpp.vm.Gc.enable(true);
			cpp.vm.Gc.run(false);
			if(usedMB() > ClientPrefs.data.songGcLimitMB) cpp.vm.Gc.run(true);
			cpp.vm.Gc.enable(false);
		}
		#end
	}

	public static function pauseForLoading():Void
	{
		#if cpp
		if(pauses++ == 0) cpp.vm.Gc.enable(false);
		#end
	}

	public static function resumeAfterLoading():Void
	{
		#if cpp
		if (pauses <= 0) return;
		if (--pauses == 0) cpp.vm.Gc.enable(enabled && !songHold);
		#end
	}

	public static function collectFully():Void
	{
		#if cpp
		cpp.vm.Gc.enable(true);
		cpp.vm.Gc.run(true);
		if(pauses > 0) cpp.vm.Gc.enable(false);
		else apply();
		#end
	}

	public static function applyFreeSpace():Void
	{
		#if cpp
		cpp.vm.Gc.setTargetFreeSpacePercentage(Std.int(Math.max(10, ClientPrefs.data.gcFreeSpace)));
		#end
	}

	public static function collectNow():Void
	{
		#if cpp
		if (pauses == 0) cpp.vm.Gc.run(false);
		#end
	}

	public static function usedMB():Float
	{
		#if cpp
		return cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_USAGE) / 1048576;
		#else
		return 0;
		#end
	}

	public static function shouldCompact():Bool
		return usedMB() <= COMPACT_LIMIT_MB;
}
