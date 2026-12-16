using Avalonia;
using Avalonia.Controls;
using Avalonia.Media;
using Lyra.Windows.Core;

namespace Lyra.Windows.Rendering;

/// <summary>Night-mode clock: Digital / Analog / Minimal (+ seconds).</summary>
public sealed class ClockControl : Control
{
    private readonly Func<LyraSettings> _settings;
    private readonly Func<IReadOnlyList<Rgb>> _accents;

    public ClockControl(Func<LyraSettings> settings, Func<IReadOnlyList<Rgb>> accents)
    {
        _settings = settings;
        _accents = accents;
        IsHitTestVisible = false;
    }

    public override void Render(DrawingContext ctx)
    {
        base.Render(ctx);
        var s = _settings();
        if (!s.ShowClock) return;
        var now = DateTime.Now;
        var center = new Point(Bounds.Width / 2, Bounds.Height / 2);

        switch (s.ClockStyle)
        {
            case ClockStyle.Digital:
            {
                string date = now.ToString("ddd d MMM");
                Draw.TextCentered(ctx, date, new Point(center.X, center.Y - 70), 20, Rgb.White.WithAlpha(0.55));
                string time = s.ShowSeconds ? now.ToString("h:mm:ss") : now.ToString("h:mm");
                var ft = new FormattedText(time, System.Globalization.CultureInfo.CurrentCulture,
                    FlowDirection.LeftToRight,
                    new Typeface(Draw.Face(), FontStyle.Normal, FontWeight.Light),
                    110, Draw.White(0.95));
                ctx.DrawText(ft, new Point(center.X - ft.Width / 2, center.Y - ft.Height / 2 + 14));
                break;
            }
            case ClockStyle.Minimal:
            {
                string time = now.ToString("h:mm");
                var ft = new FormattedText(time, System.Globalization.CultureInfo.CurrentCulture,
                    FlowDirection.LeftToRight,
                    new Typeface(Draw.Face(), FontStyle.Normal, FontWeight.Thin),
                    150, Draw.White(0.9));
                ctx.DrawText(ft, new Point(center.X - ft.Width / 2, center.Y - ft.Height / 2));
                break;
            }
            case ClockStyle.Analog:
            {
                double r = Math.Min(Bounds.Width, Bounds.Height) / 2 - 8;
                var accent = Draw.Accent(_accents(), 0);
                ctx.DrawEllipse(null, Draw.Pen(Rgb.White.WithAlpha(0.15), 2), center, r, r);
                for (int i = 0; i < 12; i++)
                {
                    double ang = i * Math.PI / 6;
                    bool major = i % 3 == 0;
                    var p0 = new Point(center.X + Math.Cos(ang) * (r - (major ? 16 : 10)), center.Y + Math.Sin(ang) * (r - (major ? 16 : 10)));
                    var p1 = new Point(center.X + Math.Cos(ang) * (r - 4), center.Y + Math.Sin(ang) * (r - 4));
                    ctx.DrawLine(Draw.Pen(Rgb.White.WithAlpha(major ? 0.7 : 0.35), major ? 3 : 1.5), p0, p1);
                }
                double hourAngle = ((now.Hour % 12) + now.Minute / 60.0) * Math.PI / 6 - Math.PI / 2;
                double minuteAngle = (now.Minute + now.Second / 60.0) * Math.PI / 30 - Math.PI / 2;
                double secondAngle = now.Second * Math.PI / 30 - Math.PI / 2;
                DrawHand(ctx, center, hourAngle, r * 0.5, 7, Rgb.White);
                DrawHand(ctx, center, minuteAngle, r * 0.75, 4.5, Rgb.White);
                if (s.ShowSeconds) DrawHand(ctx, center, secondAngle, r * 0.85, 1.8, accent);
                ctx.DrawEllipse(Draw.Brush(accent), null, center, 5, 5);
                Draw.TextCentered(ctx, now.ToString("ddd d MMM"),
                    new Point(center.X, center.Y + r * 0.55), 16, Rgb.White.WithAlpha(0.5));
                break;
            }
        }
    }

    private static void DrawHand(DrawingContext ctx, Point center, double angle, double length, double width, Rgb color)
    {
        var end = new Point(center.X + Math.Cos(angle) * length, center.Y + Math.Sin(angle) * length);
        ctx.DrawLine(new Pen(Draw.Brush(color), width) { LineCap = PenLineCap.Round }, center, end);
    }
}
