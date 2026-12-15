import 'package:material_ui/material_ui.dart';

/// Barra de búsqueda reutilizable.
///
/// El diseño visual (colores, borde, forma y tamaño) se define globalmente en
/// el `SearchBarThemeData` de los temas claro y oscuro.
class AppSearchBar extends StatefulWidget {
  const AppSearchBar({
    super.key,
    required this.hintText,
    required this.onChanged,
    this.value = '',
    this.clearButtonTooltip,
  });

  final String hintText;
  final String value;
  final ValueChanged<String> onChanged;
  final String? clearButtonTooltip;

  @override
  State<AppSearchBar> createState() => _AppSearchBarState();
}

class _AppSearchBarState extends State<AppSearchBar> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant AppSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleChanged(String value) {
    widget.onChanged(value);
    setState(() {});
  }

  void _clear() {
    _controller.clear();
    setState(() {});
    widget.onChanged('');
  }

  @override
  Widget build(BuildContext context) {
    return SearchBar(
      controller: _controller,
      hintText: widget.hintText,
      leading: const Icon(Icons.search_rounded),
      textInputAction: TextInputAction.search,
      onChanged: _handleChanged,
      trailing: _controller.text.isEmpty
          ? null
          : [
              IconButton(
                tooltip: widget.clearButtonTooltip,
                onPressed: _clear,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
    );
  }
}
