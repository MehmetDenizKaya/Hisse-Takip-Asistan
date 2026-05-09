class SymbolUtils {
  /// Herhangi bir sembolü Yahoo Finance formatına (.IS eklenmiş) çevirir
  static String toYahoo(String sembol) {
    if (sembol.endsWith('.IS')) return sembol;
    return '$sembol.IS';
  }

  /// Herhangi bir sembolü TradingView formatına (.IS silinmiş) çevirir
  static String toBase(String sembol) {
    return sembol.replaceAll('.IS', '');
  }
}
