import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/http/pgc_roaming.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:material_ui/material_ui.dart';

class PgcRoamingPage extends StatefulWidget {
  const PgcRoamingPage({super.key});

  @override
  State<PgcRoamingPage> createState() => _PgcRoamingPageState();
}

class _PgcRoamingPageState extends State<PgcRoamingPage> {
  Future<void> _edit(String area, String label) async {
    final current = Pref.pgcServers[area];
    final field = GlobalKey<FormFieldState<String>>();
    final value = await showDialog<String>(
      context: context,
      builder: (context) {
        void save() {
          if (!field.currentState!.validate()) return;
          final text = field.currentState!.value ?? '';
          Navigator.pop(context, PgcRoaming.serverOrigin(text) ?? '');
        }

        return AlertDialog(
          scrollable: true,
          title: Text('$label解析服务器'),
          content: TextFormField(
            key: field,
            initialValue: current,
            autofocus: true,
            autocorrect: false,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'HTTPS 地址',
              hintText: 'example.com:443',
              helperText: '搜索和解析会向此地址发送主账号 AccessKey 前 32 位',
              helperMaxLines: 2,
            ),
            validator: (value) =>
                value != null &&
                    value.trim().isNotEmpty &&
                    PgcRoaming.serverOrigin(value) == null
                ? '请输入有效的 HTTPS 服务器地址'
                : null,
            onFieldSubmitted: (_) => save(),
          ),
          actions: [
            if (current != null)
              TextButton(
                onPressed: () => Navigator.pop(context, ''),
                child: Text(
                  '清除',
                  style: TextStyle(color: ColorScheme.of(context).error),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            TextButton(onPressed: save, child: const Text('保存')),
          ],
        );
      },
    );
    if (value == null || !mounted) return;
    await Pref.savePgcServer(area, value);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final servers = Pref.pgcServers;
    final colors = ColorScheme.of(context);
    final hintStyle = TextStyle(fontSize: 13, color: colors.onSurfaceVariant);
    return SimpleScaffold(
      appBar: AppBar(title: const Text('解除番剧区域限制')),
      body: ListView(
        padding: MediaQuery.paddingOf(context).copyWith(top: 0),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '解析服务器',
                    style: TextStyle(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '已配置 ${servers.length} / ${PgcRoaming.areas.length}',
                  style: hintStyle,
                ),
              ],
            ),
          ),
          for (final entry in PgcRoaming.areas.entries) ...[
            ListTile(
              dense: true,
              title: Text(entry.value, style: const TextStyle(fontSize: 15)),
              subtitle: Text(servers[entry.key] ?? '未配置', style: hintStyle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _edit(entry.key, entry.value),
            ),
            Divider(
              height: 1,
              indent: 16,
              endIndent: 16,
              color: colors.outlineVariant,
            ),
          ],
        ],
      ),
    );
  }
}
