#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <psapi.h>
#include <pdh.h>
#include <pdhmsg.h>
#include <objbase.h>
#include <oleauto.h>
#include <wbemidl.h>
#include <string.h>
#include <wchar.h>
#include <stdlib.h>
#include "sysstats.h"

typedef int (*NvmlInitFn)(void);
typedef int (*NvmlCountFn)(unsigned int *);
typedef int (*NvmlHandleFn)(unsigned int, void **);
typedef struct { unsigned int gpu; unsigned int memory; } NvmlUtil;
typedef int (*NvmlUtilFn)(void *, NvmlUtil *);

static volatile LONG statsStarted = 0;
static volatile LONGLONG statsAsked = 0;
static volatile double statsCpu = -1;
static volatile double statsGpu = -1;
static volatile double statsTemp = -1;
static volatile double statsMemory = -1;
static volatile LONG statsSource = 0;

static ULONGLONG cpuIdle = 0, cpuTotal = 0;
static bool cpuReady = false;

static HMODULE nvml = NULL;
static NvmlUtilFn nvmlUtil = NULL;
static void *nvmlDevices[16];
static unsigned int nvmlCount = 0;
static bool nvmlTried = false;

static PDH_HQUERY gpuQuery = NULL;
static PDH_HCOUNTER gpuCounter = NULL;
static bool gpuPdhTried = false;

static PDH_HQUERY zoneQuery = NULL;
static PDH_HCOUNTER zoneCounter = NULL;
static bool zoneTried = false;

static IWbemLocator *wbemLocator = NULL;
static IWbemServices *lhmServices = NULL;
static IWbemServices *ohmServices = NULL;
static ULONGLONG lhmRetry = 0, ohmRetry = 0;

static ULONGLONG fileTimeValue(const FILETIME &t)
{
	return ((ULONGLONG)t.dwHighDateTime << 32) | t.dwLowDateTime;
}

static void sampleCpu()
{
	FILETIME idle, kernel, user;
	if (!GetSystemTimes(&idle, &kernel, &user))
	{
		statsCpu = -1;
		return;
	}
	ULONGLONG i = fileTimeValue(idle);
	ULONGLONG t = fileTimeValue(kernel) + fileTimeValue(user);
	if (cpuReady && t > cpuTotal)
	{
		double busy = 1.0 - (double)(i - cpuIdle) / (double)(t - cpuTotal);
		if (busy < 0) busy = 0;
		if (busy > 1) busy = 1;
		statsCpu = busy * 100.0;
	}
	cpuIdle = i;
	cpuTotal = t;
	cpuReady = true;
}

static void sampleMemory()
{
	PROCESS_MEMORY_COUNTERS info;
	info.cb = sizeof(info);
	if (GetProcessMemoryInfo(GetCurrentProcess(), &info, sizeof(info)))
		statsMemory = (double)info.WorkingSetSize;
}

static void openNvml()
{
	nvmlTried = true;
	nvml = LoadLibraryW(L"nvml.dll");
	if (!nvml)
	{
		wchar_t path[MAX_PATH];
		DWORD n = GetEnvironmentVariableW(L"ProgramW6432", path, MAX_PATH);
		if (n == 0 || n >= MAX_PATH) n = GetEnvironmentVariableW(L"ProgramFiles", path, MAX_PATH);
		if (n > 0 && n < MAX_PATH - 64)
		{
			wcscat(path, L"\\NVIDIA Corporation\\NVSMI\\nvml.dll");
			nvml = LoadLibraryW(path);
		}
	}
	if (!nvml) return;
	NvmlInitFn init = (NvmlInitFn)(void *)GetProcAddress(nvml, "nvmlInit_v2");
	NvmlCountFn count = (NvmlCountFn)(void *)GetProcAddress(nvml, "nvmlDeviceGetCount_v2");
	NvmlHandleFn handle = (NvmlHandleFn)(void *)GetProcAddress(nvml, "nvmlDeviceGetHandleByIndex_v2");
	nvmlUtil = (NvmlUtilFn)(void *)GetProcAddress(nvml, "nvmlDeviceGetUtilizationRates");
	if (!init || !count || !handle || !nvmlUtil || init() != 0)
	{
		nvmlUtil = NULL;
		return;
	}
	unsigned int total = 0;
	if (count(&total) != 0) total = 0;
	for (unsigned int d = 0; d < total && nvmlCount < 16; d++)
	{
		void *dev = NULL;
		if (handle(d, &dev) == 0 && dev) nvmlDevices[nvmlCount++] = dev;
	}
	if (nvmlCount == 0) nvmlUtil = NULL;
}

static double pdhArrayValue(PDH_HCOUNTER counter, bool sum)
{
	DWORD size = 0, count = 0;
	PDH_STATUS s = PdhGetFormattedCounterArrayW(counter, PDH_FMT_DOUBLE | PDH_FMT_NOCAP100, &size, &count, NULL);
	if (s != (PDH_STATUS)PDH_MORE_DATA || size == 0) return -1;
	PDH_FMT_COUNTERVALUE_ITEM_W *items = (PDH_FMT_COUNTERVALUE_ITEM_W *)malloc(size);
	if (!items) return -1;
	double result = -1;
	if (PdhGetFormattedCounterArrayW(counter, PDH_FMT_DOUBLE | PDH_FMT_NOCAP100, &size, &count, items) == ERROR_SUCCESS)
	{
		double total = 0, best = -1;
		for (DWORD k = 0; k < count; k++)
		{
			if (items[k].FmtValue.CStatus != PDH_CSTATUS_VALID_DATA && items[k].FmtValue.CStatus != PDH_CSTATUS_NEW_DATA) continue;
			double v = items[k].FmtValue.doubleValue;
			total += v;
			if (v > best) best = v;
		}
		result = sum ? total : best;
	}
	free(items);
	return result;
}

static void sampleGpu()
{
	if (!nvmlTried) openNvml();
	if (nvmlUtil)
	{
		double best = -1;
		for (unsigned int d = 0; d < nvmlCount; d++)
		{
			NvmlUtil u;
			if (nvmlUtil(nvmlDevices[d], &u) == 0 && (double)u.gpu > best) best = (double)u.gpu;
		}
		statsGpu = best;
		if (best >= 0) return;
	}
	if (!gpuPdhTried)
	{
		gpuPdhTried = true;
		if (PdhOpenQueryW(NULL, 0, &gpuQuery) == ERROR_SUCCESS)
		{
			if (PdhAddEnglishCounterW(gpuQuery, L"\\GPU Engine(*engtype_3D)\\Utilization Percentage", 0, &gpuCounter) != ERROR_SUCCESS)
			{
				PdhCloseQuery(gpuQuery);
				gpuQuery = NULL;
			}
			else
				PdhCollectQueryData(gpuQuery);
		}
		else
			gpuQuery = NULL;
	}
	if (!gpuQuery) return;
	if (PdhCollectQueryData(gpuQuery) != ERROR_SUCCESS) return;
	double v = pdhArrayValue(gpuCounter, true);
	if (v > 100) v = 100;
	statsGpu = v;
}

static double hwinfoTemp()
{
	HANDLE map = OpenFileMappingW(FILE_MAP_READ, FALSE, L"Global\\HWiNFO_SENS_SM2");
	if (!map) return -1;
	const unsigned char *base = (const unsigned char *)MapViewOfFile(map, FILE_MAP_READ, 0, 0, 0);
	if (!base)
	{
		CloseHandle(map);
		return -1;
	}
	MEMORY_BASIC_INFORMATION region;
	SIZE_T mapped = VirtualQuery(base, &region, sizeof(region)) ? region.RegionSize : 0;
	double best = -1, fallback = -1;
	DWORD offset = mapped >= 44 ? *(const DWORD *)(base + 32) : 0;
	DWORD stride = mapped >= 44 ? *(const DWORD *)(base + 36) : 0;
	DWORD count = mapped >= 44 ? *(const DWORD *)(base + 40) : 0;
	if (stride >= 316 && count < 1000000 && (ULONGLONG)offset + (ULONGLONG)count * stride <= mapped)
	{
		for (DWORD k = 0; k < count; k++)
		{
			const unsigned char *r = base + offset + (size_t)k * stride;
			if (*(const DWORD *)r != 1) continue;
			char label[129];
			memcpy(label, r + 12, 128);
			label[128] = 0;
			char unit[17];
			memcpy(unit, r + 268, 16);
			unit[16] = 0;
			double v;
			memcpy(&v, r + 284, sizeof(double));
			if (strchr(unit, 'F')) v = (v - 32.0) * 5.0 / 9.0;
			if (v <= 0 || v > 150) continue;
			if (strstr(label, "CPU Package") || strstr(label, "Tctl/Tdie"))
			{
				if (best < 0) best = v;
			}
			else if (strncmp(label, "Core", 4) == 0 && strstr(label, "Max"))
			{
				if (v > fallback) fallback = v;
			}
		}
	}
	UnmapViewOfFile(base);
	CloseHandle(map);
	return best > 0 ? best : fallback;
}

static double wmiTemp(const wchar_t *ns, IWbemServices **svc, ULONGLONG *retry)
{
	if (!*svc)
	{
		ULONGLONG now = GetTickCount64();
		if (now < *retry) return -1;
		*retry = now + 30000;
		if (!wbemLocator && FAILED(CoCreateInstance(CLSID_WbemLocator, NULL, CLSCTX_INPROC_SERVER, IID_IWbemLocator, (LPVOID *)&wbemLocator)))
		{
			wbemLocator = NULL;
			return -1;
		}
		BSTR path = SysAllocString(ns);
		HRESULT hr = wbemLocator->ConnectServer(path, NULL, NULL, NULL, 0, NULL, NULL, svc);
		SysFreeString(path);
		if (FAILED(hr) || !*svc)
		{
			*svc = NULL;
			return -1;
		}
		CoSetProxyBlanket(*svc, RPC_C_AUTHN_WINNT, RPC_C_AUTHZ_NONE, NULL, RPC_C_AUTHN_LEVEL_CALL, RPC_C_IMP_LEVEL_IMPERSONATE, NULL, EOAC_NONE);
	}
	BSTR lang = SysAllocString(L"WQL");
	BSTR query = SysAllocString(L"SELECT Name, Identifier, Value FROM Sensor WHERE SensorType='Temperature'");
	IEnumWbemClassObject *list = NULL;
	HRESULT hr = (*svc)->ExecQuery(lang, query, WBEM_FLAG_FORWARD_ONLY | WBEM_FLAG_RETURN_IMMEDIATELY, NULL, &list);
	SysFreeString(lang);
	SysFreeString(query);
	if (FAILED(hr) || !list)
	{
		(*svc)->Release();
		*svc = NULL;
		return -1;
	}
	double best = -1, fallback = -1;
	IWbemClassObject *obj = NULL;
	ULONG got = 0;
	while (list->Next(2000, 1, &obj, &got) == WBEM_S_NO_ERROR && got == 1)
	{
		VARIANT name, id, value;
		VariantInit(&name);
		VariantInit(&id);
		VariantInit(&value);
		obj->Get(L"Name", 0, &name, NULL, NULL);
		obj->Get(L"Identifier", 0, &id, NULL, NULL);
		obj->Get(L"Value", 0, &value, NULL, NULL);
		double v = value.vt == VT_R4 ? (double)value.fltVal : (value.vt == VT_R8 ? value.dblVal : -1);
		bool cpu = id.vt == VT_BSTR && id.bstrVal && wcsstr(id.bstrVal, L"cpu") != NULL;
		if (cpu && v > 0 && v < 150 && name.vt == VT_BSTR && name.bstrVal)
		{
			if (wcsstr(name.bstrVal, L"Package") || wcsstr(name.bstrVal, L"Tctl"))
			{
				if (best < 0) best = v;
			}
			else if (v > fallback)
				fallback = v;
		}
		VariantClear(&name);
		VariantClear(&id);
		VariantClear(&value);
		obj->Release();
		obj = NULL;
	}
	list->Release();
	return best > 0 ? best : fallback;
}

static double zoneTemp()
{
	if (!zoneTried)
	{
		zoneTried = true;
		if (PdhOpenQueryW(NULL, 0, &zoneQuery) == ERROR_SUCCESS)
		{
			if (PdhAddEnglishCounterW(zoneQuery, L"\\Thermal Zone Information(*)\\Temperature", 0, &zoneCounter) != ERROR_SUCCESS)
			{
				PdhCloseQuery(zoneQuery);
				zoneQuery = NULL;
			}
		}
		else
			zoneQuery = NULL;
	}
	if (!zoneQuery) return -1;
	if (PdhCollectQueryData(zoneQuery) != ERROR_SUCCESS) return -1;
	double k = pdhArrayValue(zoneCounter, false);
	if (k <= 200) return -1;
	return k - 273.15;
}

static void sampleTemp()
{
	double t = hwinfoTemp();
	LONG source = 1;
	if (t <= 0)
	{
		t = wmiTemp(L"ROOT\\LibreHardwareMonitor", &lhmServices, &lhmRetry);
		source = 2;
	}
	if (t <= 0)
	{
		t = wmiTemp(L"ROOT\\OpenHardwareMonitor", &ohmServices, &ohmRetry);
		source = 3;
	}
	if (t <= 0)
	{
		t = zoneTemp();
		source = 4;
	}
	if (t <= 0)
	{
		t = -1;
		source = 0;
	}
	statsTemp = t;
	statsSource = source;
}

static DWORD WINAPI statsLoop(LPVOID)
{
	CoInitializeEx(NULL, COINIT_MULTITHREADED);
	SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_BELOW_NORMAL);
	ULONGLONG nextTemp = 0;
	bool idle = true;
	for (;;)
	{
		ULONGLONG now = GetTickCount64();
		if ((LONGLONG)now - statsAsked > 3000)
		{
			idle = true;
			Sleep(200);
			continue;
		}
		if (idle)
		{
			cpuReady = false;
			idle = false;
		}
		sampleMemory();
		sampleCpu();
		sampleGpu();
		if (now >= nextTemp)
		{
			sampleTemp();
			nextTemp = now + 2000;
		}
		Sleep(500);
	}
	return 0;
}

static void statsTouch()
{
	InterlockedExchange64(&statsAsked, (LONGLONG)GetTickCount64());
	if (InterlockedCompareExchange(&statsStarted, 1, 0) == 0)
	{
		HANDLE t = CreateThread(NULL, 0, statsLoop, NULL, 0, NULL);
		if (t) CloseHandle(t);
	}
}

extern "C" double sysStatsCpu(void)
{
	statsTouch();
	return statsCpu;
}

extern "C" double sysStatsGpu(void)
{
	statsTouch();
	return statsGpu;
}

extern "C" double sysStatsTemp(void)
{
	statsTouch();
	return statsTemp;
}

extern "C" double sysStatsMemory(void)
{
	statsTouch();
	return statsMemory;
}

extern "C" int sysStatsTempSource(void)
{
	statsTouch();
	return (int)statsSource;
}
