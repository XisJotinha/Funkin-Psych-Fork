package debug.stats;

#if (cpp && windows)
@:build(notefield.native.NativeMacro.build())
@:cppFileCode('
extern "C" double sysStatsCpu(void);
extern "C" double sysStatsGpu(void);
extern "C" double sysStatsTemp(void);
extern "C" double sysStatsMemory(void);
extern "C" int sysStatsTempSource(void);
')
#end
class SysStats
{
	public static function cpuUsage():Float
	{
		#if(cpp && windows)
		var v:Float = untyped __cpp__('sysStatsCpu()');
		return v;
		#else
		return -1;
		#end
	}

	public static function gpuUsage():Float
	{
		#if(cpp && windows)
		var v:Float = untyped __cpp__('sysStatsGpu()');
		return v;
		#else
		return -1;
		#end
	}

	public static function cpuTemp():Float
	{
		#if(cpp && windows)
		var v:Float = untyped __cpp__('sysStatsTemp()');
		return v;
		#else
		return -1;
		#end
	}

	public static function gameMemory():Float
	{
		#if(cpp && windows)
		var v:Float = untyped __cpp__('sysStatsMemory()');
		if(v >= 0) return v;
		#end
		return debug.FPSCounter.currentRAM();
	}

	public static function cpuTempSource():String
	{
		#if(cpp && windows)
		var s:Int = untyped __cpp__('sysStatsTempSource()');
		return switch (s)
		{
			case 1: 'HWiNFO';
			case 2: 'LibreHardwareMonitor';
			case 3: 'OpenHardwareMonitor';
			case 4: 'ACPI';
			default: '';
		}
		#else
		return '';
		#end
	}
}
