part of './command_it.dart';

/// `MockCommand` allows you to easily mock an Command for your Unit and UI tests
/// Mocking a command with `mockito` https://pub.dartlang.org/packages/mockito has its limitations.
class MockCommand<TParam, TResult> extends Command<TParam, TResult> {
  /// Internal storage for queued results - use [queueResultsForNextRunCall] to set
  List<CommandResult<TParam, TResult>>? returnValuesForNextRun;

  /// the last value that was passed when run or the command directly was called
  TParam? lastPassedValueToRun;

  /// Number of times run or the command directly was called
  int runCount = 0;

  /// constructor that can take an optional `ValueListenable` to control if the command can be run
  /// if the wrapped function has `void` as return type [noResult] has to be `true`
  /// [withProgressHandle] if `true` creates a [ProgressHandle] to enable progress simulation in tests
  MockCommand({
    required super.initialValue,
    super.noParamValue = false,
    super.noReturnValue = false,
    super.restriction,
    super.ifRestrictedRunInstead,
    super.includeLastResultInCommandResults = false,
    super.errorFilter,
    super.errorFilterFn,
    super.notifyOnlyWhenValueChanges = false,
    super.name,
    bool withProgressHandle = false,
  }) {
    _commandResult
        .where((result) => result.hasData)
        .listen((result, _) => value = result.data as TResult);

    // Create ProgressHandle if requested for testing progress-aware commands
    if (withProgressHandle) {
      _handle = ProgressHandle();
    }
  }

  /// Can either be called directly or by calling the object itself because Commands are callable classes
  /// Will increase [runCount] and assign [lastPassedValueToRun] the value of [param]
  /// If you have queued a result with [queueResultsForNextRunCall] it will be copies tho the output stream.
  /// [isRunning], [canRun] and [results] will work as with a real command.
  @override
  void run([TParam? param]) {
    if (_restriction?.value == true) {
      _ifRestrictedRunInstead?.call(param);
      return;
    }
    if (!_canRun.value) {
      return;
    }

    _isRunning.value = true;
    runCount++;
    lastPassedValueToRun = param;
    if (returnValuesForNextRun != null) {
      returnValuesForNextRun!
          .map((entry) {
            if ((entry.isRunning || entry.hasError) &&
                _includeLastResultInCommandResults) {
              return CommandResult<TParam, TResult>(
                param,
                value,
                entry.error,
                entry.isRunning,
                errorReaction: entry.errorReaction,
                stackTrace: entry.stackTrace,
              );
            }
            return entry;
          })
          .forEach((x) => _commandResult.value = x);
    } else if (_noReturnValue) {
      notifyListeners();
    } else {
      // ignore: avoid_print
      print('No values for execution queued');
    }
    _isRunning.value = false;
  }

  /// For a more fine grained control to simulate the different states of an [Command]
  /// there are these functions
  /// `startRun` will issue a [CommandResult] with
  /// data: null
  /// error: null
  /// isRunning : true
  void startRun([TParam? param]) {
    lastPassedValueToRun = param;
    _commandResult.value = CommandResult<TParam, TResult>(
      param,
      _includeLastResultInCommandResults ? value : null,
      null,
      true,
    );
    _isRunning.value = true;
  }

  /// `endRunWithData` will issue a [CommandResult] with
  /// data: [data]
  /// error: null
  /// isRunning : false
  void endRunWithData(TResult data) {
    value = data;
    _commandResult.value = CommandResult<TParam, TResult>(
      lastPassedValueToRun,
      data,
      null,
      false,
    );
    if (_name != null) {
      Command.loggingHandler?.call(_name, _commandResult.value);
    }
    _isRunning.value = false;
  }

  /// `endRunWithError` will issue a [CommandResult] with
  /// data: null
  /// error: Exception([message])
  /// isRunning : false
  void endRunWithError(String message) {
    _handleErrorFiltered(
      lastPassedValueToRun,
      Exception(message),
      StackTrace.current,
    );
    _isRunning.value = false;
    if (_name != null) {
      Command.loggingHandler?.call(_name, _commandResult.value);
    }
  }

  /// `endRunNoData` will issue a [CommandResult] with
  /// data: null
  /// error: null
  /// isRunning : false
  void endRunNoData() {
    _commandResult.value = CommandResult<TParam, TResult>(
      lastPassedValueToRun,
      _includeLastResultInCommandResults ? value : null,
      null,
      false,
    );
    if (_name != null) {
      Command.loggingHandler?.call(_name, _commandResult.value);
    }
    _isRunning.value = false;
  }

  /// to be able to simulate any output of the command when it is called you can here queue the output data for the next run call
  // ignore: use_setters_to_change_properties
  void queueResultsForNextRunCall(List<CommandResult<TParam, TResult>> values) {
    returnValuesForNextRun = values;
  }

  /// Simulates a progress update for testing progress-aware commands.
  ///
  /// Requires the MockCommand to be created with `withProgressHandle: true`.
  ///
  /// Example:
  /// ```dart
  /// final mockCommand = MockCommand<int, String>(
  ///   initialValue: '',
  ///   withProgressHandle: true,
  /// );
  /// mockCommand.updateMockProgress(0.5);
  /// expect(mockCommand.progress.value, 0.5);
  /// ```
  void updateMockProgress(double value) {
    assert(
      _handle != null,
      'MockCommand must be created with withProgressHandle: true to simulate progress updates',
    );
    _handle!.updateProgress(value);
  }

  /// Simulates a status message update for testing progress-aware commands.
  ///
  /// Requires the MockCommand to be created with `withProgressHandle: true`.
  ///
  /// Example:
  /// ```dart
  /// final mockCommand = MockCommand<int, String>(
  ///   initialValue: '',
  ///   withProgressHandle: true,
  /// );
  /// mockCommand.updateMockStatusMessage('Processing...');
  /// expect(mockCommand.statusMessage.value, 'Processing...');
  /// ```
  void updateMockStatusMessage(String? message) {
    assert(
      _handle != null,
      'MockCommand must be created with withProgressHandle: true to simulate status message updates',
    );
    _handle!.updateStatusMessage(message);
  }

  /// Simulates cancellation for testing progress-aware commands.
  ///
  /// Requires the MockCommand to be created with `withProgressHandle: true`.
  ///
  /// Example:
  /// ```dart
  /// final mockCommand = MockCommand<int, String>(
  ///   initialValue: '',
  ///   withProgressHandle: true,
  /// );
  /// mockCommand.mockCancel();
  /// expect(mockCommand.isCanceled.value, true);
  /// ```
  void mockCancel() {
    assert(
      _handle != null,
      'MockCommand must be created with withProgressHandle: true to simulate cancellation',
    );
    _handle!.cancel();
  }

  @override
  // ignore: unused_element_parameter
  Future<TResult> _run([TParam? param]) async {
    // Not implemented - MockCommand overrides run() directly instead of using _run()
    throw UnimplementedError();
  }
}
