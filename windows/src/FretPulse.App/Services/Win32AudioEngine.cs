using System.Runtime.InteropServices;
using FretPulse.Core;

namespace FretPulse.App.Services;

/// <summary>
/// Native Win32 winmm.dll low-latency multi-voice PCM output + real-time waveIn microphone pitch capture.
/// </summary>
public sealed class Win32AudioEngine : IDisposable
{
    public const int SampleRate = 44100;

    [StructLayout(LayoutKind.Sequential)]
    private struct WaveFormatEx
    {
        public ushort wFormatTag;
        public ushort nChannels;
        public uint nSamplesPerSec;
        public uint nAvgBytesPerSec;
        public ushort nBlockAlign;
        public ushort wBitsPerSample;
        public ushort cbSize;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct WaveHdr
    {
        public IntPtr lpData;
        public uint dwBufferLength;
        public uint dwBytesRecorded;
        public IntPtr dwUser;
        public uint dwFlags;
        public uint dwLoops;
        public IntPtr lpNext;
        public IntPtr reserved;
    }

    private delegate void WaveInProc(IntPtr hwi, uint uMsg, IntPtr dwInstance, IntPtr dwParam1, IntPtr dwParam2);

    [DllImport("winmm.dll")]
    private static extern int waveOutOpen(out IntPtr phwo, uint uDeviceID, ref WaveFormatEx pwfx, IntPtr dwCallback, IntPtr dwInstance, uint fdwOpen);

    [DllImport("winmm.dll")]
    private static extern int waveOutPrepareHeader(IntPtr hwo, IntPtr pwh, uint cbwh);

    [DllImport("winmm.dll")]
    private static extern int waveOutUnprepareHeader(IntPtr hwo, IntPtr pwh, uint cbwh);

    [DllImport("winmm.dll")]
    private static extern int waveOutWrite(IntPtr hwo, IntPtr pwh, uint cbwh);

    [DllImport("winmm.dll")]
    private static extern int waveOutReset(IntPtr hwo);

    [DllImport("winmm.dll")]
    private static extern int waveOutClose(IntPtr hwo);

    [DllImport("winmm.dll")]
    private static extern int waveInOpen(out IntPtr phwi, uint uDeviceID, ref WaveFormatEx pwfx, WaveInProc dwCallback, IntPtr dwInstance, uint fdwOpen);

    [DllImport("winmm.dll")]
    private static extern int waveInPrepareHeader(IntPtr hwi, IntPtr pwh, uint cbwh);

    [DllImport("winmm.dll")]
    private static extern int waveInAddBuffer(IntPtr hwi, IntPtr pwh, uint cbwh);

    [DllImport("winmm.dll")]
    private static extern int waveInStart(IntPtr hwi);

    [DllImport("winmm.dll")]
    private static extern int waveInStop(IntPtr hwi);

    [DllImport("winmm.dll")]
    private static extern int waveInReset(IntPtr hwi);

    [DllImport("winmm.dll")]
    private static extern int waveInClose(IntPtr hwi);

    private const uint WAVE_MAPPER = unchecked((uint)-1);
    private const uint CALLBACK_FUNCTION = 0x00030000;
    private const uint WIM_DATA = 0x3C0;
    private const uint WHDR_DONE = 0x00000001;

    private readonly IntPtr[] _outHandles = new IntPtr[4];
    private readonly Queue<(IntPtr Handle, IntPtr HdrPtr, GCHandle Pin)> _activeBuffers = new();
    private int _nextVoice;
    private readonly object _lock = new();

    private IntPtr _waveInHandle;
    private WaveInProc? _waveInCallback;
    private readonly List<(IntPtr HdrPtr, GCHandle Pin, short[] Buffer)> _inBuffers = [];

    public bool IsMicListening { get; private set; }
    public event Action<float[]>? AudioFrameCaptured;

    public Win32AudioEngine()
    {
        var fmt = CreatePcmFormat();
        for (int i = 0; i < _outHandles.Length; i++)
        {
            waveOutOpen(out _outHandles[i], WAVE_MAPPER, ref fmt, IntPtr.Zero, IntPtr.Zero, 0);
        }
    }

    private static WaveFormatEx CreatePcmFormat() => new()
    {
        wFormatTag = 1,
        nChannels = 1,
        nSamplesPerSec = SampleRate,
        wBitsPerSample = 16,
        nBlockAlign = 2,
        nAvgBytesPerSec = SampleRate * 2,
        cbSize = 0
    };

    public void PlaySamples(ReadOnlySpan<float> samples)
    {
        if (samples.Length == 0) return;
        short[] pcm = SynthDsp.ToPcm16(samples);

        lock (_lock)
        {
            ReclaimCompletedBuffers();
            IntPtr hwo = _outHandles[_nextVoice];
            _nextVoice = (_nextVoice + 1) % _outHandles.Length;
            if (hwo == IntPtr.Zero) return;

            var pin = GCHandle.Alloc(pcm, GCHandleType.Pinned);
            var hdr = new WaveHdr
            {
                lpData = pin.AddrOfPinnedObject(),
                dwBufferLength = (uint)(pcm.Length * 2)
            };
            IntPtr hdrPtr = Marshal.AllocHGlobal(Marshal.SizeOf<WaveHdr>());
            Marshal.StructureToPtr(hdr, hdrPtr, false);

            uint size = (uint)Marshal.SizeOf<WaveHdr>();
            if (waveOutPrepareHeader(hwo, hdrPtr, size) == 0)
            {
                waveOutWrite(hwo, hdrPtr, size);
                _activeBuffers.Enqueue((hwo, hdrPtr, pin));
            }
            else
            {
                Marshal.FreeHGlobal(hdrPtr);
                pin.Free();
            }
        }
    }

    private void ReclaimCompletedBuffers()
    {
        int count = _activeBuffers.Count;
        uint size = (uint)Marshal.SizeOf<WaveHdr>();
        for (int i = 0; i < count; i++)
        {
            var item = _activeBuffers.Dequeue();
            var hdr = Marshal.PtrToStructure<WaveHdr>(item.HdrPtr);
            if ((hdr.dwFlags & WHDR_DONE) != 0)
            {
                waveOutUnprepareHeader(item.Handle, item.HdrPtr, size);
                Marshal.FreeHGlobal(item.HdrPtr);
                item.Pin.Free();
            }
            else
            {
                _activeBuffers.Enqueue(item);
            }
        }
    }

    public bool StartMicrophone()
    {
        if (IsMicListening) return true;
        var fmt = CreatePcmFormat();
        _waveInCallback = OnWaveInMessage;
        if (waveInOpen(out _waveInHandle, WAVE_MAPPER, ref fmt, _waveInCallback, IntPtr.Zero, CALLBACK_FUNCTION) != 0)
        {
            _waveInHandle = IntPtr.Zero;
            return false;
        }

        uint size = (uint)Marshal.SizeOf<WaveHdr>();
        for (int i = 0; i < 3; i++)
        {
            var buf = new short[4096];
            var pin = GCHandle.Alloc(buf, GCHandleType.Pinned);
            var hdr = new WaveHdr
            {
                lpData = pin.AddrOfPinnedObject(),
                dwBufferLength = (uint)(buf.Length * 2)
            };
            IntPtr hdrPtr = Marshal.AllocHGlobal(Marshal.SizeOf<WaveHdr>());
            Marshal.StructureToPtr(hdr, hdrPtr, false);
            waveInPrepareHeader(_waveInHandle, hdrPtr, size);
            waveInAddBuffer(_waveInHandle, hdrPtr, size);
            _inBuffers.Add((hdrPtr, pin, buf));
        }

        waveInStart(_waveInHandle);
        IsMicListening = true;
        return true;
    }

    private void OnWaveInMessage(IntPtr hwi, uint msg, IntPtr instance, IntPtr param1, IntPtr param2)
    {
        if (msg != WIM_DATA || !IsMicListening || param1 == IntPtr.Zero) return;
        foreach (var entry in _inBuffers)
        {
            if (entry.HdrPtr == param1)
            {
                var floats = new float[entry.Buffer.Length];
                for (int i = 0; i < floats.Length; i++)
                    floats[i] = entry.Buffer[i] / 32768.0f;

                AudioFrameCaptured?.Invoke(floats);

                if (IsMicListening && _waveInHandle != IntPtr.Zero)
                {
                    waveInAddBuffer(_waveInHandle, entry.HdrPtr, (uint)Marshal.SizeOf<WaveHdr>());
                }
                break;
            }
        }
    }

    public void StopMicrophone()
    {
        if (!IsMicListening) return;
        IsMicListening = false;
        if (_waveInHandle != IntPtr.Zero)
        {
            waveInStop(_waveInHandle);
            waveInReset(_waveInHandle);
            foreach (var b in _inBuffers)
            {
                Marshal.FreeHGlobal(b.HdrPtr);
                b.Pin.Free();
            }
            _inBuffers.Clear();
            waveInClose(_waveInHandle);
            _waveInHandle = IntPtr.Zero;
        }
    }

    public void Dispose()
    {
        StopMicrophone();
        lock (_lock)
        {
            foreach (var h in _outHandles)
            {
                if (h != IntPtr.Zero)
                {
                    waveOutReset(h);
                    waveOutClose(h);
                }
            }
            while (_activeBuffers.TryDequeue(out var item))
            {
                Marshal.FreeHGlobal(item.HdrPtr);
                item.Pin.Free();
            }
        }
    }
}
