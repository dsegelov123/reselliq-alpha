import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/scanner_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Supabase.initialize(
    url: 'https://xlbersphkvvfkamwdrht.supabase.co',
    anonKey: 'sb_publishable_LSFDpeM6lTR4nlNgbBwXxQ__ROPByKE',
  );

  runApp(const ResellIQApp());
}

class ResellIQApp extends StatelessWidget {
  const ResellIQApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ResellIQ',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        primaryColor: Colors.greenAccent,
        scaffoldBackgroundColor: Colors.black,
        textTheme: GoogleFonts.plusJakartaSansTextTheme(
          ThemeData.dark().textTheme,
        ),
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.greenAccent,
          brightness: Brightness.dark,
        ),
      ),
      home: const ScannerScreen(),
    );
  }
}
