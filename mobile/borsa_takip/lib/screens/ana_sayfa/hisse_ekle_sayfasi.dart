import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/api_service.dart';

class HisseEkleSayfasi extends StatefulWidget {
  final String? initialSembol;
  const HisseEkleSayfasi({super.key, this.initialSembol});
  @override
  State<HisseEkleSayfasi> createState() => _HisseEkleSayfasiState();
}

class _HisseEkleSayfasiState extends State<HisseEkleSayfasi> {
  final _sembolCtrl = TextEditingController();
  final _maliyetCtrl = TextEditingController();
  final _adetCtrl = TextEditingController();
  
  List<dynamic> _suggestions = [];
  Map<String, dynamic>? _selectedStock;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialSembol != null) {
      _sembolCtrl.text = widget.initialSembol!;
    }
  }

  Future<void> _search(String q) async {
    if (q.length < 2) {
      if (mounted) setState(() => _suggestions = []);
      return;
    }
    setState(() => _searching = true);
    try {
      final results = await ApiService.searchMarket(q);
      if (mounted) {
        setState(() {
          _suggestions = results;
          _searching = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _kaydet() async {
    if (_selectedStock == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen listeden bir hisse seçin.')),
      );
      return;
    }
    final double m = double.tryParse(_maliyetCtrl.text.replaceAll(',', '.')) ?? 0;
    final double a = double.tryParse(_adetCtrl.text) ?? 0;
    
    if (a > 0) {
      await ApiService.addToPortfolio(_selectedStock!['sembol'], a, m);
      if (mounted) Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Geçerli bir adet giriniz.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      appBar: AppBar(title: const Text('Hisse Ekle', style: TextStyle(fontWeight: FontWeight.bold))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('HİSSE ARA', style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(
              controller: _sembolCtrl,
              onChanged: _search,
              decoration: InputDecoration(
                hintText: 'Örn: THYAO, ASELS...',
                filled: true,
                fillColor: const Color(0xFF161B22),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                prefixIcon: const Icon(Icons.search, color: Colors.white38),
                suffixIcon: _searching ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2)) : null,
              ),
            ),
            if (_suggestions.isNotEmpty) _buildSuggestions(),
            if (_selectedStock != null) _buildSelectedStockCard(),
            const SizedBox(height: 24),
            _buildInputFields(),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _kaydet,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00D4AA),
                minimumSize: const Size(double.infinity, 56),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('PORTFÖYE EKLE', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSuggestions() {
    return Container(
      margin: const EdgeInsets.only(top: 4),
      constraints: const BoxConstraints(maxHeight: 200),
      decoration: BoxDecoration(color: const Color(0xFF161B22), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF30363D))),
      child: ListView.builder(
        shrinkWrap: true,
        itemCount: _suggestions.length,
        itemBuilder: (ctx, idx) {
          final s = _suggestions[idx];
          return ListTile(
            title: Text(s['sembol'].toString().replaceAll('.IS', ''), style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(s['isim'] ?? '', style: const TextStyle(fontSize: 12, color: Colors.white38)),
            onTap: () {
              setState(() {
                _selectedStock = s;
                _sembolCtrl.text = s['sembol'].toString().replaceAll('.IS', '');
                _suggestions = [];
              });
            },
          );
        },
      ),
    );
  }

  Widget _buildSelectedStockCard() {
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: const Color(0xFF00D4AA).withAlpha(15), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF00D4AA).withAlpha(40))),
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: Color(0xFF00D4AA)),
          const SizedBox(width: 12),
          Expanded(child: Text('${_selectedStock!['sembol']} Seçildi', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF00D4AA)))),
        ],
      ),
    );
  }

  Widget _buildInputFields() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('MALİYET (₺)', style: TextStyle(color: Colors.white54, fontSize: 11)),
              const SizedBox(height: 6),
              TextField(
                controller: _maliyetCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: InputDecoration(
                  filled: true, 
                  fillColor: const Color(0xFF161B22), 
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('ADET', style: TextStyle(color: Colors.white54, fontSize: 11)),
              const SizedBox(height: 6),
              TextField(
                controller: _adetCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  filled: true, 
                  fillColor: const Color(0xFF161B22), 
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
