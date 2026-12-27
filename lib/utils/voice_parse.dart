/// Understands short spoken money phrases in English or Roman Urdu, e.g.
/// "petrol 2000", "lunch five hundred", "salary 85 hazar mili",
/// "Ali ko 500 udhaar diye".
class VoiceMoney {
  VoiceMoney({this.amount, this.category, this.isIncome, this.gave, this.note = ''});
  final double? amount;
  final String? category;
  final bool? isIncome;

  /// Khata: true = you gave, false = you got.
  final bool? gave;
  final String note;
}

const Map<String, double> _words = {
  'zero': 0,
  'one': 1,
  'ek': 1,
  'two': 2,
  'do': 2,
  'three': 3,
  'teen': 3,
  'four': 4,
  'char': 4,
  'chaar': 4,
  'five': 5,
  'panch': 5,
  'paanch': 5,
  'six': 6,
  'chay': 6,
  'che': 6,
  'seven': 7,
  'saat': 7,
  'eight': 8,
  'aath': 8,
  'nine': 9,
  'nau': 9,
  'ten': 10,
  'das': 10,
  'eleven': 11,
  'twelve': 12,
  'fifteen': 15,
  'pandra': 15,
  'twenty': 20,
  'bees': 20,
  'thirty': 30,
  'tees': 30,
  'forty': 40,
  'chalees': 40,
  'fifty': 50,
  'pachas': 50,
  'sixty': 60,
  'seventy': 70,
  'eighty': 80,
  'ninety': 90,
  'half': 0.5,
  'adha': 0.5,
};
const Map<String, double> _mult = {
  'hundred': 100,
  'sau': 100,
  'so': 100,
  'thousand': 1000,
  'hazar': 1000,
  'hazaar': 1000,
  'k': 1000,
  'lakh': 100000,
  'lac': 100000,
  'lakh.': 100000,
  'million': 1000000,
  'crore': 10000000,
};

const _cats = <String, List<String>>{
  'Fuel': ['petrol', 'diesel', 'fuel', 'cng'],
  'Food': [
    'food',
    'khana',
    'lunch',
    'dinner',
    'breakfast',
    'nashta',
    'chai',
    'tea',
    'pizza',
    'burger',
    'restaurant',
    'biryani',
  ],
  'Transport': ['uber', 'careem', 'indrive', 'rickshaw', 'bus', 'taxi', 'fare', 'kiraya gari', 'metro'],
  'Rent': ['rent', 'kiraya'],
  'Bills': ['bill', 'bijli', 'electricity', 'gas', 'water', 'pani'],
  'Mobile & Internet': ['mobile', 'load', 'balance', 'internet', 'wifi', 'package'],
  'Health': ['doctor', 'medicine', 'dawai', 'dawa', 'hospital', 'pharmacy'],
  'Education': ['fees', 'fee', 'school', 'university', 'books', 'kitab', 'course'],
  'Shopping': ['shopping', 'clothes', 'kapre', 'kapray', 'shoes', 'joote', 'daraz'],
  'Groceries': ['grocery', 'groceries', 'sabzi', 'atta', 'doodh', 'milk', 'rashan', 'ration'],
  'Charity': ['sadqa', 'sadaqah', 'zakat', 'charity', 'khairat'],
  'Family': ['family', 'ammi', 'abbu', 'kids', 'bachay'],
  'Entertainment': ['movie', 'cinema', 'netflix', 'game'],
  'Salary': ['salary', 'tankhwah', 'tankhwa', 'pay'],
  'Freelance': ['freelance', 'fiverr', 'upwork', 'client'],
  'Business': ['sale', 'business', 'dukaan', 'profit'],
  'Gift': ['gift', 'tohfa', 'eidi'],
  'Refund': ['refund', 'wapis'],
};
const _income = ['received', 'income', 'mila', 'mili', 'mile', 'earned', 'got paid', 'aaye', 'aya', 'aayi'];
const _gave = ['diye', 'diya', 'di', 'gave', 'given', 'udhaar diya', 'udhar diya', 'lent', 'de diye', 'bheje'];
const _got = ['liye', 'liya', 'li', 'got', 'received', 'mile', 'mila', 'wapis', 'return', 'paid back', 'jama'];

double? parseAmount(String text) {
  final t = text.toLowerCase().replaceAll(',', '');
  final digit = RegExp(r'(\d+(?:\.\d+)?)\s*(k|thousand|hazar|hazaar|lakh|lac|hundred|sau|million|crore)?\b')
      .firstMatch(t);
  if (digit != null) {
    var v = double.parse(digit.group(1)!);
    final m = digit.group(2);
    if (m != null) v *= _mult[m]!;
    return v;
  }
  // Spelled-out numbers: "five hundred", "do hazar", "paanch sau".
  double total = 0, current = 0;
  var any = false;
  for (final w in t.split(RegExp(r'[^a-z]+'))) {
    if (_words.containsKey(w)) {
      current += _words[w]!;
      any = true;
    } else if (_mult.containsKey(w) && w != 'so') {
      current = (current == 0 ? 1 : current) * _mult[w]!;
      if (_mult[w]! >= 1000) {
        total += current;
        current = 0;
      }
      any = true;
    }
  }
  return any ? total + current : null;
}

bool _has(String t, List<String> words) => words.any((w) => RegExp('\\b${RegExp.escape(w)}\\b').hasMatch(t));

VoiceMoney parseVoiceMoney(String text) {
  final t = text.toLowerCase();
  String? cat;
  for (final e in _cats.entries) {
    if (_has(t, e.value)) {
      cat = e.key;
      break;
    }
  }
  final income =
      cat == 'Salary' ||
      cat == 'Freelance' ||
      cat == 'Business' ||
      cat == 'Gift' ||
      cat == 'Refund' ||
      _has(t, _income);
  bool? gave;
  if (_has(t, _gave)) {
    gave = true;
  } else if (_has(t, _got)) {
    gave = false;
  }
  final note = text
      .replaceAll(RegExp(r'\d[\d,.]*\s*(k|thousand|hazar|hazaar|lakh|lac|hundred|sau)?', caseSensitive: false), '')
      .replaceAll(RegExp(r'\b(rs|rupees|rupay|rupaye|pkr)\b', caseSensitive: false), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return VoiceMoney(amount: parseAmount(t), category: cat, isIncome: income, gave: gave, note: note);
}
