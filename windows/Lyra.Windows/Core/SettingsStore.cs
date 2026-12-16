using System.ComponentModel;
using System.Runtime.CompilerServices;

namespace Lyra.Windows.Core;

/// <summary>
/// Observable settings holder persisted as JSON in
/// %APPDATA%/Lyra/settings.json. Every mutation saves and notifies.
/// </summary>
public sealed class SettingsStore : INotifyPropertyChanged
{
    public static readonly SettingsStore Shared = new();
    public const string Version = "3.0.0";

    private LyraSettings _settings;
    private readonly string _filePath;

    public event PropertyChangedEventHandler? PropertyChanged;

    private SettingsStore()
    {
        string dir = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Lyra");
        Directory.CreateDirectory(dir);
        _filePath = Path.Combine(dir, "settings.json");
        _settings = Load(_filePath);
    }

    private static LyraSettings Load(string path)
    {
        try
        {
            if (File.Exists(path))
                return LyraSettings.FromJson(File.ReadAllText(path));
        }
        catch
        {
            // Corrupt settings fall back to defaults.
        }
        return new LyraSettings();
    }

    public LyraSettings Settings => _settings;

    /// <summary>Mutate settings, persist, and notify listeners.</summary>
    public void Update(Action<LyraSettings> mutate)
    {
        mutate(_settings);
        Save();
        OnPropertyChanged(nameof(Settings));
    }

    public void Save()
    {
        try
        {
            File.WriteAllText(_filePath, _settings.ToJson());
        }
        catch
        {
            // Persistence failures must never crash the app.
        }
    }

    private void OnPropertyChanged([CallerMemberName] string? name = null)
        => PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));
}
