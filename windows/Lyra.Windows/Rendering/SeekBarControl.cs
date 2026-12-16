using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Media;
using Lyra.Windows.Core;

namespace Lyra.Windows.Rendering;

/// <summary>
/// Seek bar with drag support (mirrors the macOS now-playing card):
/// shows playback progress; dragging scrubs and reports on release.
/// </summary>
public sealed class SeekBarControl : Control
{
    public event Action<double>? SeekRequested;
    public event Action<bool>? DragChanged;

    public double Progress { get; set; } // 0..1 (displayed)
    public double DragProgress { get; private set; }
    public bool IsDragging { get; private set; }
    public Rgb Accent { get; set; } = new(120, 130, 255);

    public SeekBarControl()
    {
        Height = 14;
        Cursor = new Cursor(StandardCursorType.Hand);
    }

    public override void Render(DrawingContext ctx)
    {
        base.Render(ctx);
        double w = Bounds.Width;
        double midY = Bounds.Height / 2;
        double p = IsDragging ? DragProgress : Math.Clamp(Progress, 0, 1);
        ctx.DrawRectangle(Draw.White(0.18), null, new Rect(0, midY - 2, w, 4), 2, 2);
        ctx.DrawRectangle(Draw.Brush(Accent), null, new Rect(0, midY - 2, w * p, 4), 2, 2);
        ctx.DrawEllipse(Draw.White(1), null, new Point(w * p, midY), IsDragging ? 7 : 5, IsDragging ? 7 : 5);
    }

    protected override void OnPointerPressed(PointerPressedEventArgs e)
    {
        base.OnPointerPressed(e);
        IsDragging = true;
        DragProgress = FractionFrom(e);
        e.Pointer.Capture(this);
        DragChanged?.Invoke(true);
        InvalidateVisual();
        e.Handled = true;
    }

    protected override void OnPointerMoved(PointerEventArgs e)
    {
        base.OnPointerMoved(e);
        if (!IsDragging) return;
        DragProgress = FractionFrom(e);
        InvalidateVisual();
    }

    protected override void OnPointerReleased(PointerReleasedEventArgs e)
    {
        base.OnPointerReleased(e);
        if (!IsDragging) return;
        IsDragging = false;
        e.Pointer.Capture(null);
        SeekRequested?.Invoke(DragProgress);
        DragChanged?.Invoke(false);
        InvalidateVisual();
        e.Handled = true;
    }

    private double FractionFrom(PointerEventArgs e)
    {
        var pos = e.GetPosition(this);
        return Bounds.Width > 0 ? Math.Clamp(pos.X / Bounds.Width, 0, 1) : 0;
    }
}
