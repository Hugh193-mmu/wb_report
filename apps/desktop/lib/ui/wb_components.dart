import 'package:flutter/material.dart';

import 'wb_theme.dart';

/// ---------------------------------------------------------------------------
/// 深色现代组件库：卡片 / 按钮 / 统计块 / 步骤条 / 拖放区 / 进度 / 告警 / 日志。
/// 全部为纯 UI 组件，不含业务逻辑；业务逻辑仍由 wb_home_page.dart 负责。
/// ---------------------------------------------------------------------------

/// 通用卡片：深色渐变表面 + 细描边 + 顶部强调条。
class WbCard extends StatelessWidget {
  const WbCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(WbSpace.lg),
    this.accent,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget body = DecoratedBox(
      decoration: BoxDecoration(
        gradient: WbGradients.surface,
        borderRadius: BorderRadius.circular(WbRadii.card),
        border: Border.all(color: WbColors.stroke),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x66000000), blurRadius: 30, offset: Offset(0, 12)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(WbRadii.card),
        child: Stack(
          children: <Widget>[
            if (accent != null)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: Container(
                  height: 2,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: <Color>[accent!, accent!.al(0.0)],
                    ),
                  ),
                ),
              ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
    if (onTap == null) return body;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(WbRadii.card),
        onTap: onTap,
        child: body,
      ),
    );
  }
}

/// 区块标题：标题 + 可选副标题 + 右侧操作。
class WbSectionHeader extends StatelessWidget {
  const WbSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (icon != null) ...<Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: WbColors.brand.al(0.14),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: WbColors.brand.al(0.28)),
            ),
            child: Icon(icon, size: 18, color: WbColors.brand),
          ),
          const SizedBox(width: WbSpace.sm),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: t.titleMedium),
              if (subtitle != null) ...<Widget>[
                const SizedBox(height: 4),
                Text(subtitle!, style: t.bodySmall),
              ],
            ],
          ),
        ),
        if (trailing != null) ...<Widget>[const SizedBox(width: WbSpace.sm), trailing!],
      ],
    );
  }
}

/// 主按钮：品牌渐变 + 外发光。
class WbPrimaryButton extends StatelessWidget {
  const WbPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null && !loading;
    final Widget row = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (loading)
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
          )
        else if (icon != null)
          Icon(icon, size: 18, color: Colors.white),
        const SizedBox(width: 8),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ],
    );
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: WbGradients.brand,
            borderRadius: BorderRadius.circular(WbRadii.control),
            boxShadow: enabled
                ? <BoxShadow>[
                    BoxShadow(color: WbColors.brand.al(0.35), blurRadius: 20, offset: const Offset(0, 8)),
                  ]
                : null,
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(WbRadii.control),
            onTap: enabled ? onPressed : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: row,
            ),
          ),
        ),
      ),
    );
  }
}

/// 次按钮：玻璃描边。
class WbSecondaryButton extends StatelessWidget {
  const WbSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final Widget row = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (icon != null) ...<Widget>[
          Icon(icon, size: 18, color: WbColors.textSecondary),
          const SizedBox(width: 8),
        ],
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: WbColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w500),
        ),
      ],
    );
    return Opacity(
      opacity: onPressed == null ? 0.5 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(WbRadii.control),
          onTap: onPressed,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            decoration: BoxDecoration(
              color: WbColors.surfaceAlt.al(0.7),
              borderRadius: BorderRadius.circular(WbRadii.control),
              border: Border.all(color: WbColors.stroke),
            ),
            child: row,
          ),
        ),
      ),
    );
  }
}

/// 文字按钮。
class WbGhostButton extends StatelessWidget {
  const WbGhostButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.color,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final Color c = color ?? WbColors.brand;
    return TextButton.icon(
      onPressed: onPressed,
      icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 16, color: c),
      label: Text(label, style: TextStyle(color: c, fontWeight: FontWeight.w500)),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(WbRadii.control)),
      ),
    );
  }
}

/// 圆形图标按钮。
class WbIconButton extends StatelessWidget {
  const WbIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: WbColors.surfaceAlt.al(0.8),
              border: Border.all(color: WbColors.stroke),
            ),
            child: Icon(icon, size: 18, color: color ?? WbColors.textSecondary),
          ),
        ),
      ),
    );
  }
}

/// 指标块：标签 + 数值 + 可选图标。
class WbStatTile extends StatelessWidget {
  const WbStatTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.accent,
    this.hint,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color? accent;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final Color c = accent ?? WbColors.brand;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: WbColors.surfaceAlt.al(0.55),
        borderRadius: BorderRadius.circular(WbRadii.inner),
        border: Border.all(color: WbColors.stroke),
      ),
      child: Row(
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: c.al(0.16),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 17, color: c),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(label, style: Theme.of(context).textTheme.labelSmall),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: WbColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                if (hint != null)
                  Text(hint!, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 小标签；可选 [onRemove] 显示 × 按钮（用于"移除已选"）。
class WbTag extends StatelessWidget {
  const WbTag({super.key, required this.label, this.color, this.icon, this.onRemove, this.onRemoveLong});

  final String label;
  final Color? color;
  final IconData? icon;
  final VoidCallback? onRemove;
  final String? onRemoveLong;

  @override
  Widget build(BuildContext context) {
    final Color c = color ?? WbColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.al(0.12),
        borderRadius: BorderRadius.circular(WbRadii.pill),
        border: Border.all(color: c.al(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: c),
            const SizedBox(width: 5),
          ],
          Text(label, style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w500)),
          if (onRemove != null) ...<Widget>[
            const SizedBox(width: 4),
            InkWell(
              onTap: onRemove,
              borderRadius: BorderRadius.circular(WbRadii.pill),
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(Icons.close, size: 14, color: c, semanticLabel: onRemoveLong ?? '移除'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 步骤条：已完成 / 进行中 / 待处理。
class WbStepper extends StatelessWidget {
  const WbStepper({super.key, required this.steps, this.currentIndex = 0});

  final List<String> steps;
  final int currentIndex;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (var i = 0; i < steps.length; i++) ...<Widget>[
          _StepDot(index: i, label: steps[i], state: i < currentIndex ? _StepState.done : (i == currentIndex ? _StepState.active : _StepState.todo)),
          if (i < steps.length - 1)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.only(top: 13, left: 8, right: 8),
                decoration: BoxDecoration(
                  color: i < currentIndex ? WbColors.brand.al(0.6) : WbColors.stroke,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

enum _StepState { done, active, todo }

class _StepDot extends StatelessWidget {
  const _StepDot({required this.index, required this.label, required this.state});

  final int index;
  final String label;
  final _StepState state;

  @override
  Widget build(BuildContext context) {
    final bool done = state == _StepState.done;
    final bool active = state == _StepState.active;
    final Color c = done
        ? WbColors.brand
        : (active ? WbColors.brand : WbColors.textMuted);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done
                ? WbColors.brand
                : (active ? WbColors.brand.al(0.18) : WbColors.surfaceAlt),
            border: Border.all(color: done || active ? WbColors.brand : WbColors.stroke, width: 1.4),
          ),
          child: done
              ? const Icon(Icons.check, size: 15, color: Colors.white)
              : Center(
                  child: Text(
                    '${index + 1}',
                    style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            color: state == _StepState.todo ? WbColors.textMuted : WbColors.textSecondary,
            fontSize: 12,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

/// 虚线边框（拖放区用）。
class WbDashedBorder extends StatelessWidget {
  const WbDashedBorder({
    super.key,
    required this.child,
    this.color = WbColors.stroke,
    this.radius = WbRadii.card,
  });

  final Widget child;
  final Color color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashPainter(color: color, radius: radius),
      child: child,
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Path path = Path()
      ..addRRect(RRect.fromRectAndRadius(rect.deflate(1), Radius.circular(radius)));
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        final double end = d + 7 > metric.length ? metric.length : d + 7;
        canvas.drawPath(metric.extractPath(d, end), paint);
        d = end + 6;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

/// 拖放区：图标 + 主标题 + 说明 + 操作按钮。
class WbDropZone extends StatelessWidget {
  const WbDropZone({
    super.key,
    required this.title,
    required this.subtitle,
    required this.actions,
    this.icon = Icons.folder_open,
    this.highlight = false,
  });

  final String title;
  final String subtitle;
  final Widget actions;
  final IconData icon;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return WbDashedBorder(
      color: highlight ? WbColors.brand.al(0.55) : WbColors.stroke,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: WbSpace.md, vertical: WbSpace.lg),
        child: Column(
          children: <Widget>[
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: WbGradients.brand,
                boxShadow: <BoxShadow>[
                  BoxShadow(color: WbColors.brand.al(0.3), blurRadius: 18, offset: const Offset(0, 6)),
                ],
              ),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(color: WbColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            actions,
          ],
        ),
      ),
    );
  }
}

/// 生成进度面板。
class WbProgressPanel extends StatelessWidget {
  const WbProgressPanel({
    super.key,
    required this.title,
    required this.detail,
    this.steps = const <String>[],
    this.doneIndex = -1,
  });

  final String title;
  final String detail;
  final List<String> steps;
  final int doneIndex;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(WbSpace.md),
      decoration: BoxDecoration(
        color: WbColors.surfaceAlt.al(0.5),
        borderRadius: BorderRadius.circular(WbRadii.inner),
        border: Border.all(color: WbColors.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: WbColors.brand),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(color: WbColors.textPrimary, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(detail, style: Theme.of(context).textTheme.bodySmall),
          if (steps.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: doneIndex < 0 ? null : (doneIndex + 1) / steps.length,
                minHeight: 4,
                backgroundColor: WbColors.strokeSoft,
                valueColor: const AlwaysStoppedAnimation<Color>(WbColors.brand),
              ),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < steps.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: <Widget>[
                    Icon(
                      i <= doneIndex ? Icons.check_circle : Icons.radio_button_unchecked,
                      size: 15,
                      color: i <= doneIndex ? WbColors.success : WbColors.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      steps[i],
                      style: TextStyle(
                        color: i <= doneIndex ? WbColors.textSecondary : WbColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// 提示卡片：info / warn / success / danger。
class WbAlertCard extends StatelessWidget {
  const WbAlertCard({
    super.key,
    required this.title,
    this.lines = const <String>[],
    this.kind = WbAlertKind.info,
    this.icon,
  });

  final String title;
  final List<String> lines;
  final WbAlertKind kind;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final Color c = switch (kind) {
      WbAlertKind.info => WbColors.info,
      WbAlertKind.warn => WbColors.warning,
      WbAlertKind.success => WbColors.success,
      WbAlertKind.danger => WbColors.danger,
    };
    final IconData i = icon ??
        switch (kind) {
          WbAlertKind.info => Icons.info_outline,
          WbAlertKind.warn => Icons.warning_amber_rounded,
          WbAlertKind.success => Icons.check_circle_outline,
          WbAlertKind.danger => Icons.error_outline,
        };
    return Container(
      padding: const EdgeInsets.all(WbSpace.md),
      decoration: BoxDecoration(
        color: c.al(0.08),
        borderRadius: BorderRadius.circular(WbRadii.inner),
        border: Border.all(color: c.al(0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(i, size: 17, color: c),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(color: c, fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          if (lines.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  line,
                  style: const TextStyle(color: WbColors.textSecondary, fontSize: 12.5, height: 1.5),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

enum WbAlertKind { info, warn, success, danger }

/// 日志控制台。
class WbLogConsole extends StatelessWidget {
  const WbLogConsole({super.key, required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final String text = lines.isEmpty ? '（空）' : lines.join('\n');
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxHeight: 220),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0B0F16),
        borderRadius: BorderRadius.circular(WbRadii.inner),
        border: Border.all(color: WbColors.strokeSoft),
      ),
      child: SingleChildScrollView(
        reverse: true,
        child: SelectableText(
          text,
          style: const TextStyle(
            fontFamily: 'Consolas',
            fontFamilyFallback: <String>['Menlo', 'monospace'],
            fontSize: 12,
            height: 1.55,
            color: WbColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// 空状态。
class WbEmptyState extends StatelessWidget {
  const WbEmptyState({
    super.key,
    required this.title,
    this.description,
    this.icon = Icons.inbox_outlined,
  });

  final String title;
  final String? description;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: WbColors.surfaceAlt,
              border: Border.all(color: WbColors.stroke),
            ),
            child: Icon(icon, color: WbColors.textMuted, size: 24),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(color: WbColors.textSecondary, fontWeight: FontWeight.w600),
          ),
          if (description != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              description!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
