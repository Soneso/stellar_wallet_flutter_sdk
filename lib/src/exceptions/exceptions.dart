// Copyright 2023 The Stellar Wallet Flutter SDK Authors. All rights reserved.
// Use of this source code is governed by a license that can be
// found in the LICENSE file.

import 'package:stellar_flutter_sdk/stellar_flutter_sdk.dart' as flutter_sdk;
import 'package:stellar_wallet_flutter_sdk/src/asset/asset_id.dart';
import 'package:http/http.dart' as http;

// The type name is passed by each class because web release builds minify
// the names that runtimeType returns.
String _exceptionText(String typeName, String message) =>
    message.isEmpty ? typeName : '$typeName: $message';

class AnchorErrorResponse {
  String error;
  AnchorErrorResponse(this.error);
}

class WalletException implements Exception {
  Exception? cause;
  String message;

  WalletException(this.message, {this.cause}) : super();

  @override
  String toString() => _exceptionText('WalletException', message);
}

class AnchorRequestException implements WalletException {
  AnchorRequestException(this.message, {this.cause}) : super();

  @override
  Exception? cause;

  @override
  String message;

  @override
  String toString() => _exceptionText('AnchorRequestException', message);
}

class HorizonRequestFailedException implements WalletException {
  @override
  Exception? cause;

  @override
  late String message;

  flutter_sdk.ErrorResponse response;

  late int errorCode;

  HorizonRequestFailedException(this.response) : super() {
    message = response.body;
    errorCode = response.code;
  }

  @override
  String toString() => _exceptionText('HorizonRequestFailedException', message);
}

// validation exceptions

class ValidationException implements WalletException {
  @override
  Exception? cause;

  @override
  String message;

  ValidationException(this.message, {this.cause}) : super();

  @override
  String toString() => _exceptionText('ValidationException', message);
}

class InvalidStartingBalanceException implements ValidationException {
  @override
  Exception? cause;

  @override
  late String message;

  InvalidStartingBalanceException() : super() {
    message =
        "Starting balance must be at least 1 XLM for non-sponsored accounts and at least 0 XLM for sponsored accounts";
  }

  @override
  String toString() =>
      _exceptionText('InvalidStartingBalanceException', message);
}

class PathPayOnlyOneAmountException implements ValidationException {
  @override
  Exception? cause;

  @override
  late String message;

  PathPayOnlyOneAmountException() : super() {
    message =
    "Must give sendAmount or destAmount value, but not both.";
  }

  @override
  String toString() => _exceptionText('PathPayOnlyOneAmountException', message);
}

class ClientDomainWithMemoException implements ValidationException {
  @override
  Exception? cause;

  @override
  late String message;

  ClientDomainWithMemoException() : super() {
    message = "Client domain cannot be used with memo";
  }

  @override
  String toString() => _exceptionText('ClientDomainWithMemoException', message);
}

class InvalidAnchorServiceUrl implements ValidationException {
  @override
  Exception? cause;

  @override
  late String message;

  Exception e;
  InvalidAnchorServiceUrl(this.e) : super() {
    message = "Anchor service URL is invalid";
  }

  @override
  String toString() => _exceptionText('InvalidAnchorServiceUrl', message);
}

class InvalidMemoIdException implements ValidationException {
  @override
  Exception? cause;

  @override
  late String message;

  InvalidMemoIdException() : super() {
    message = "Memo ID must be a positive integer";
  }

  @override
  String toString() => _exceptionText('InvalidMemoIdException', message);
}

class InvalidSponsoredAccountException implements ValidationException {
  @override
  Exception? cause;

  @override
  late String message;

  InvalidSponsoredAccountException() : super() {
    message =
        "No other operations are allowed with create account operation per sponsoring block";
  }

  @override
  String toString() =>
      _exceptionText('InvalidSponsoredAccountException', message);
}

// Invalid response from server

class InvalidResponseException implements WalletException {
  @override
  Exception? cause;

  @override
  String message;

  InvalidResponseException(this.message) : super();

  @override
  String toString() => _exceptionText('InvalidResponseException', message);
}

class MissingTokenException implements InvalidResponseException {
  @override
  Exception? cause;

  @override
  late String message;

  MissingTokenException() : super() {
    message = "Token was not returned";
  }

  @override
  String toString() => _exceptionText('MissingTokenException', message);
}

class MissingTransactionException implements InvalidResponseException {
  @override
  Exception? cause;

  @override
  late String message;

  MissingTransactionException() : super() {
    message = "The response did not contain a transaction";
  }

  @override
  String toString() => _exceptionText('MissingTransactionException', message);
}

class NetworkMismatchException implements InvalidResponseException {
  @override
  Exception? cause;

  @override
  late String message;

  NetworkMismatchException() : super() {
    message = "Networks don't match";
  }

  @override
  String toString() => _exceptionText('NetworkMismatchException', message);
}

class InvalidDataException implements InvalidResponseException {
  @override
  Exception? cause;

  @override
  String message;

  InvalidDataException(this.message) : super();

  @override
  String toString() => _exceptionText('InvalidDataException', message);
}

class InvalidJsonException implements InvalidResponseException {
  @override
  Exception? cause;

  @override
  late String message;

  String reason;
  dynamic json;

  InvalidJsonException(this.reason, this.json) : super() {
    message = "Invalid json response object: $reason. Json: $json";
  }

  @override
  String toString() => _exceptionText('InvalidJsonException', message);
}

// stellar exceptions

class StellarException implements WalletException {
  @override
  Exception? cause;

  @override
  String message;

  StellarException(this.message, {this.cause}) : super();

  @override
  String toString() => _exceptionText('StellarException', message);
}

class AccountNotEnoughBalanceException implements StellarException {
  @override
  Exception? cause;

  @override
  late String message;

  String accountAddress;
  BigInt accountBalance;
  BigInt transactionFees;

  AccountNotEnoughBalanceException(
      this.accountAddress, this.accountBalance, this.transactionFees)
      : super() {
    message =
        "Source account $accountAddress does not have enough XLM balance to "
        "cover ${transactionFees.toString()} XLM fees. "
        "Available balance ${accountBalance.toString()} XLM.";
  }

  @override
  String toString() =>
      _exceptionText('AccountNotEnoughBalanceException', message);
}

class TransactionSubmitFailedException implements StellarException {
  @override
  Exception? cause;

  @override
  late String message;

  flutter_sdk.SubmitTransactionResponse response;
  String? transactionResultCode;
  List<String>? operationsResultCodes;

  TransactionSubmitFailedException(this.response) : super() {
    transactionResultCode = response.extras?.resultCodes?.transactionResultCode;
    String tResCode =
        transactionResultCode != null ? transactionResultCode! : "<unknown>";
    message = "Submit transaction failed with code $tResCode.";

    if (response.extras?.resultCodes?.operationsResultCodes != null) {
      List<String?> opResCodes =
          response.extras!.resultCodes!.operationsResultCodes!;
      operationsResultCodes = List<String>.empty(growable: true);
      for (String? opReCode in opResCodes) {
        if (opReCode != null) {
          operationsResultCodes!.add(opReCode);
        }
      }
      if (operationsResultCodes!.isEmpty) {
        operationsResultCodes = null;
      } else {
        String codes = operationsResultCodes!.join(",");
        message += " Operation result codes: $codes.";
      }
    }
  }

  @override
  String toString() =>
      _exceptionText('TransactionSubmitFailedException', message);
}

class OperationsLimitExceededException implements StellarException {
  @override
  Exception? cause;

  @override
  late String message;

  OperationsLimitExceededException() : super() {
    message = "Maximum limit is 200 operations";
  }

  @override
  String toString() =>
      _exceptionText('OperationsLimitExceededException', message);
}

// recovery exceptions

class RecoveryException implements WalletException {
  @override
  Exception? cause;

  @override
  String message;

  RecoveryException(this.message) : super();

  @override
  String toString() => _exceptionText('RecoveryException', message);
}

class NoAccountSignersException implements RecoveryException {
  @override
  Exception? cause;

  @override
  late String message;

  NoAccountSignersException() : super() {
    message = "There are no signers on this recovery server";
  }

  @override
  String toString() => _exceptionText('NoAccountSignersException', message);
}

class NotAllSignaturesFetchedException implements RecoveryException {
  @override
  Exception? cause;

  @override
  late String message;

  NotAllSignaturesFetchedException() : super() {
    message = "Didn't get all recovery server signatures";
  }

  @override
  String toString() =>
      _exceptionText('NotAllSignaturesFetchedException', message);
}

class NotRegisteredWithAllException implements RecoveryException {
  @override
  Exception? cause;

  @override
  late String message;

  NotRegisteredWithAllException() : super() {
    message = "Could not register with all recovery servers";
  }

  @override
  String toString() => _exceptionText('NotRegisteredWithAllException', message);
}

class Sep10AuthNotSupported implements RecoveryException {
  Sep10AuthNotSupported(this.message, {this.cause}) : super();

  @override
  Exception? cause;

  @override
  String message;

  @override
  String toString() => _exceptionText('Sep10AuthNotSupported', message);
}

class RecoveryServerResponseError implements RecoveryException {
  RecoveryServerResponseError(this.message, {this.cause}) : super();

  @override
  Exception? cause;

  @override
  String message;

  @override
  String toString() => _exceptionText('RecoveryServerResponseError', message);
}

// Quotes exceptions

class QuoteException implements WalletException {
  @override
  Exception? cause;

  @override
  String message;

  QuoteException(this.message) : super();

  @override
  String toString() => _exceptionText('QuoteException', message);
}

class QuoteEndpointAuthRequired implements QuoteException {
  QuoteEndpointAuthRequired(this.message, {this.cause}) : super();

  @override
  Exception? cause;

  @override
  String message;

  @override
  String toString() => _exceptionText('QuoteEndpointAuthRequired', message);
}

class QuoteRequestPermissionDenied implements QuoteException {
  QuoteRequestPermissionDenied(this.message, {this.cause}) : super();

  @override
  Exception? cause;

  @override
  String message;

  @override
  String toString() => _exceptionText('QuoteRequestPermissionDenied', message);
}

// customer exceptions

class CustomerException implements WalletException {
  @override
  Exception? cause;

  @override
  String message;

  CustomerException(this.message) : super();

  @override
  String toString() => _exceptionText('CustomerException', message);
}

class CustomerUpdateException implements CustomerException {
  @override
  Exception? cause;

  @override
  late String message;

  CustomerUpdateException() : super() {
    message = "At least one SEP9 field should be updated";
  }

  @override
  String toString() => _exceptionText('CustomerUpdateException', message);
}

class UnauthorizedCustomerDeletionException implements CustomerException {
  @override
  Exception? cause;

  @override
  late String message;

  String account;

  UnauthorizedCustomerDeletionException(this.account) : super() {
    message = "Unauthorized to delete customer account $account";
  }

  @override
  String toString() =>
      _exceptionText('UnauthorizedCustomerDeletionException', message);
}

class CustomerNotFoundException implements CustomerException {
  @override
  Exception? cause;

  @override
  late String message;

  String account;

  CustomerNotFoundException(this.account) : super() {
    message = "Customer not found for account $account";
  }

  @override
  String toString() => _exceptionText('CustomerNotFoundException', message);
}

class ErrorOnDeletingCustomerException implements CustomerException {
  @override
  Exception? cause;

  @override
  late String message;

  String account;

  ErrorOnDeletingCustomerException(this.account) : super() {
    message = "Error on deleting customer for account $account";
  }

  @override
  String toString() =>
      _exceptionText('ErrorOnDeletingCustomerException', message);
}

class KYCServerNotFoundException implements CustomerException {
  @override
  Exception? cause;

  @override
  late String message;

  KYCServerNotFoundException() : super() {
    message = "Required KYC server URL not found";
  }

  @override
  String toString() => _exceptionText('KYCServerNotFoundException', message);
}

class AnchorQuoteServerNotFoundException implements CustomerException {
  @override
  Exception? cause;

  @override
  late String message;

  AnchorQuoteServerNotFoundException() : super() {
    message = "Required Anchor Quote Server URL not found";
  }

  @override
  String toString() =>
      _exceptionText('AnchorQuoteServerNotFoundException', message);
}

// anchor exceptions

class AnchorException implements WalletException {
  @override
  Exception? cause;

  @override
  String message;

  AnchorException(this.message) : super();

  @override
  String toString() => _exceptionText('AnchorException', message);
}

class AnchorAssetException implements AnchorException {
  @override
  Exception? cause;

  @override
  String message;

  AnchorAssetException(this.message) : super();

  @override
  String toString() => _exceptionText('AnchorAssetException', message);
}

class AnchorTransactionNotFoundException implements AnchorException {
  @override
  Exception? cause;

  @override
  String message;

  AnchorTransactionNotFoundException(this.message, this.cause) : super();

  @override
  String toString() =>
      _exceptionText('AnchorTransactionNotFoundException', message);
}

class BadRequestDataException implements AnchorException {
  @override
  Exception? cause;

  @override
  String message;

  BadRequestDataException(this.message, {this.cause}) : super();

  @override
  String toString() => _exceptionText('BadRequestDataException', message);
}

class AnchorAuthException implements AnchorException {
  @override
  Exception? cause;

  @override
  String message;

  AnchorAuthException(this.message, this.cause) : super();

  @override
  String toString() => _exceptionText('AnchorAuthException', message);
}

class AssetNotAcceptedForDepositException implements AnchorAssetException {
  @override
  Exception? cause;

  @override
  late String message;

  StellarAssetId assetId;

  AssetNotAcceptedForDepositException(this.assetId) : super() {
    String strId = assetId.sep38;
    message = "Asset $strId is not accepted for deposits";
  }

  @override
  String toString() =>
      _exceptionText('AssetNotAcceptedForDepositException', message);
}

class AssetNotAcceptedForWithdrawalException implements AnchorAssetException {
  @override
  Exception? cause;

  @override
  late String message;

  StellarAssetId assetId;

  AssetNotAcceptedForWithdrawalException(this.assetId) : super() {
    String strId = assetId.sep38;
    message = "Asset $strId is not accepted for withdrawals";
  }

  @override
  String toString() =>
      _exceptionText('AssetNotAcceptedForWithdrawalException', message);
}

class AssetNotEnabledForDepositException implements AnchorAssetException {
  @override
  Exception? cause;

  @override
  late String message;

  StellarAssetId assetId;

  AssetNotEnabledForDepositException(this.assetId) : super() {
    String strId = assetId.sep38;
    message = "Asset $strId is not enabled for deposits";
  }

  @override
  String toString() =>
      _exceptionText('AssetNotEnabledForDepositException', message);
}

class AssetNotEnabledForWithdrawalException implements AnchorAssetException {
  @override
  Exception? cause;

  @override
  late String message;

  StellarAssetId assetId;

  AssetNotEnabledForWithdrawalException(this.assetId) : super() {
    String strId = assetId.sep38;
    message = "Asset $strId is not enabled for withdrawals";
  }

  @override
  String toString() =>
      _exceptionText('AssetNotEnabledForWithdrawalException', message);
}

class AssetNotSupportedException implements AnchorAssetException {
  @override
  Exception? cause;

  @override
  late String message;

  AssetId assetId;

  AssetNotSupportedException(this.assetId) : super() {
    String strId = assetId.sep38;
    message = "Asset $strId is not supported";
  }

  @override
  String toString() => _exceptionText('AssetNotSupportedException', message);
}
// TODO
/*
class IncorrectTransactionStatusException implements WalletException {
  @override
  Exception? cause;

  @override
  late String message;


}*/

class AnchorAuthNotSupported implements AnchorException {
  @override
  Exception? cause;

  @override
  late String message;

  AnchorAuthNotSupported() : super() {
    message = "Anchor does not have SEP-10 auth configured in TOML file";
  }

  @override
  String toString() => _exceptionText('AnchorAuthNotSupported', message);
}

class AnchorInteractiveFlowNotSupported implements AnchorException {
  @override
  Exception? cause;

  @override
  late String message;

  AnchorInteractiveFlowNotSupported() : super() {
    message =
        "Anchor does not have SEP-24 interactive flow configured in TOML file";
  }

  @override
  String toString() =>
      _exceptionText('AnchorInteractiveFlowNotSupported', message);
}

class AnchorDepositAndWithdrawalAPINotSupported implements AnchorException {
  @override
  Exception? cause;

  @override
  late String message;

  AnchorDepositAndWithdrawalAPINotSupported() : super() {
    message =
        "Anchor does not have SEP-06 Deposit and Withdrawal API configured in TOML file";
  }

  @override
  String toString() =>
      _exceptionText('AnchorDepositAndWithdrawalAPINotSupported', message);
}

class TomlNotFoundException implements AnchorException {
  @override
  Exception? cause;

  @override
  late String message;

  TomlNotFoundException(String? msg) : super() {
    if (msg != null) {
      message = msg;
    } else {
      message = "Stellar TOML not found";
    }
  }

  @override
  String toString() => _exceptionText('TomlNotFoundException', message);
}

class DomainSignerUnexpectedResponseException implements Exception {
  final http.Response response;

  DomainSignerUnexpectedResponseException(this.response);

  @override
  String toString() {
    String code = response.statusCode.toString();
    String body = response.body;
    return "Unknown response from Domain signer - code: $code - body:$body";
  }
}

class Sep7Exception implements WalletException {
  @override
  Exception? cause;

  @override
  String message;

  Sep7Exception(this.message) : super();

  @override
  String toString() => _exceptionText('Sep7Exception', message);
}

class UnsupportedSep7OperationType implements Sep7Exception {
  UnsupportedSep7OperationType(this.message, {this.cause}) : super();

  @override
  Exception? cause;

  @override
  String message;

  @override
  String toString() => _exceptionText('UnsupportedSep7OperationType', message);
}

class Sep7MsgTooLong implements ValidationException {
  Sep7MsgTooLong(this.message, {this.cause}) : super();

  @override
  Exception? cause;

  @override
  String message;

  @override
  String toString() => _exceptionText('Sep7MsgTooLong', message);
}

class Sep7InvalidUri implements ValidationException {
  Sep7InvalidUri(this.message, {this.cause}) : super();

  @override
  Exception? cause;

  @override
  String message;

  @override
  String toString() => _exceptionText('Sep7InvalidUri', message);
}

class Sep7UriTypeNotSupported implements ValidationException {
  Sep7UriTypeNotSupported(this.message, {this.cause}) : super();

  @override
  Exception? cause;

  @override
  String message;

  @override
  String toString() => _exceptionText('Sep7UriTypeNotSupported', message);
}
