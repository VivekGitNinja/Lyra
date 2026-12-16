using Avalonia;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;

namespace Lyra.Windows.Views;

/// <summary>Simple message window (update results, notices).</summary>
public sealed class MessageWindow : Window
{
    public MessageWindow(string title, string message, string? primaryLabel = null, Action? primaryAction = null)
    {
        Title = title;
        Width = 420;
        SizeToContent = SizeToContent.Height;
        CanResize = false;
        Background = new SolidColorBrush(Avalonia.Media.Color.FromArgb(255, 11, 11, 16));
        WindowStartupLocation = WindowStartupLocation.CenterScreen;

        var stack = new StackPanel { Spacing = 12, Margin = new Thickness(20) };
        stack.Children.Add(new TextBlock
        {
            Text = title,
            FontSize = 18,
            FontWeight = FontWeight.SemiBold,
            Foreground = Brushes.White,
        });
        stack.Children.Add(new TextBlock
        {
            Text = message,
            FontSize = 13,
            Foreground = new SolidColorBrush(Avalonia.Media.Color.FromArgb(210, 255, 255, 255)),
            TextWrapping = TextWrapping.Wrap,
        });
        var buttons = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 8,
            HorizontalAlignment = HorizontalAlignment.Right,
        };
        if (primaryLabel != null && primaryAction != null)
        {
            var primary = new Button { Content = primaryLabel, Padding = new Thickness(14, 6) };
            primary.Click += (_, _) =>
            {
                primaryAction();
                Close();
            };
            buttons.Children.Add(primary);
        }
        var ok = new Button { Content = "OK", Padding = new Thickness(14, 6) };
        ok.Click += (_, _) => Close();
        buttons.Children.Add(ok);
        stack.Children.Add(buttons);
        Content = stack;
    }
}
