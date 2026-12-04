abstract final class Diagnostico {
  static const int divisorControlado = 0;

  static ResultadoDiagnostico ejecutarCiclo() {
    final fallo = _capturarFallo();

    return ResultadoDiagnostico(
      reproduccion: 'Reproducción: 10 ~/ $divisorControlado',
      diagnostico: 'Diagnóstico: ${fallo.runtimeType} (divisor = 0)',
      correccion: _corregir(),
    );
  }

  static Object _capturarFallo() {
    try {
      _dividir(10, divisorControlado);
      return StateError('No se produjo la excepción esperada');
    } catch (error) {
      return error;
    }
  }

  static int _dividir(int dividendo, int divisor) => dividendo ~/ divisor;

  static String _corregir() {
    final divisor = divisorControlado == 0 ? 1 : divisorControlado;
    final resultado = _dividir(10, divisor);
    return 'Corrección: divisor validado a $divisor; resultado = $resultado';
  }
}

class ResultadoDiagnostico {
  const ResultadoDiagnostico({
    required this.reproduccion,
    required this.diagnostico,
    required this.correccion,
  });

  final String reproduccion;
  final String diagnostico;
  final String correccion;
}
