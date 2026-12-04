import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/core/config/ambiente.dart';
import 'package:sruu/core/config/diagnostico.dart';
import 'package:sruu/core/config/logger_seguro.dart';

void main() {
  group('Configuración de ambientes', () {
    test('dev es el ambiente por defecto', () {
      expect(Ambiente.nombre, 'dev');
      expect(Ambiente.actual, Ambiente.dev);
      expect(Ambiente.apiBase, 'http://10.0.2.2:8085/api');
      expect(Ambiente.logsVerbosos, isTrue);
      expect(Ambiente.mostrarBanner, isTrue);
    });

    test('los perfiles qa y prod están definidos', () {
      expect(Ambiente.perfiles['qa']?.apiBase, 'http://44.206.131.55:8086/api');
      expect(Ambiente.perfiles['qa']?.color, Ambiente.qa.color);
      expect(Ambiente.perfiles['prod']?.apiBase, 'http://44.206.131.55:8085/api');
      expect(Ambiente.perfiles['prod']?.logsVerbosos, isFalse);
      expect(Ambiente.perfiles['prod']?.mostrarBanner, isFalse);
      expect(Ambiente.esValido('staging'), isFalse);
    });
  });

  group('LoggerSeguro', () {
    test('redacta correos, tokens y contraseñas', () {
      final resultado = LoggerSeguro.redactar(
        'correo demo@utez.edu.mx '
        'authorization=Bearer eyJhbGciOi.eyJzdWI.iOiJIUzI1 '
        'password=demo1234',
      );

      expect(resultado, isNot(contains('demo@utez.edu.mx')));
      expect(resultado, isNot(contains('eyJhbGciOi')));
      expect(resultado, isNot(contains('demo1234')));
      expect(resultado, contains('[EMAIL]'));
      expect(resultado, contains('[REDACTED]'));
    });
  });

  group('Diagnostico', () {
    test('documenta reproducción, diagnóstico y corrección', () {
      final resultado = Diagnostico.ejecutarCiclo();

      expect(resultado.reproduccion, contains('10 ~/ 0'));
      expect(resultado.diagnostico, contains('IntegerDivisionByZeroException'));
      expect(resultado.correccion, contains('resultado = 10'));
    });
  });
}
