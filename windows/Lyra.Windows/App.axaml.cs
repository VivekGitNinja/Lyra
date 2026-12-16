using Avalonia;
using Avalonia.Controls;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Markup.Xaml;

namespace Lyra.Windows;

public sealed class App : Application
{
    private AppCoordinator? _coordinator;

    public override void Initialize() => AvaloniaXamlLoader.Load(this);

    public override void OnFrameworkInitializationCompleted()
    {
        if (ApplicationLifetime is IClassicDesktopStyleApplicationLifetime desktop)
        {
            // Tray app: no main window at startup; quit only via tray/hotkey.
            desktop.ShutdownMode = ShutdownMode.OnExplicitShutdown;
            _coordinator = new AppCoordinator(desktop);
            _coordinator.Start();
            desktop.Exit += (_, _) => _coordinator?.Dispose();
        }
        base.OnFrameworkInitializationCompleted();
    }
}
