<?php

declare(strict_types=1);

namespace App\Domain\Shared\Enums;

enum CurrencyCodeEnum: string
{
    use EnumHelpers;

    case AED = 'AED';
    case AFN = 'AFN';
    case AMD = 'AMD';
    case ARS = 'ARS';
    case AUD = 'AUD';
    case AZN = 'AZN';
    case BDT = 'BDT';
    case BGN = 'BGN';
    case BHD = 'BHD';
    case BND = 'BND';
    case BRL = 'BRL';
    case BYN = 'BYN';
    case CAD = 'CAD';
    case CHF = 'CHF';
    case CNY = 'CNY';
    case CUP = 'CUP';
    case CZK = 'CZK';
    case DKK = 'DKK';
    case DZD = 'DZD';
    case EGP = 'EGP';
    case EUR = 'EUR';
    case GBP = 'GBP';
    case GEL = 'GEL';
    case HKD = 'HKD';
    case HUF = 'HUF';
    case IDR = 'IDR';
    case ILS = 'ILS';
    case INR = 'INR';
    case IQD = 'IQD';
    case IRR = 'IRR';
    case ISK = 'ISK';
    case JOD = 'JOD';
    case JPY = 'JPY';
    case KGS = 'KGS';
    case KHR = 'KHR';
    case KRW = 'KRW';
    case KWD = 'KWD';
    case KZT = 'KZT';
    case LAK = 'LAK';
    case LBP = 'LBP';
    case LYD = 'LYD';
    case MAD = 'MAD';
    case MDL = 'MDL';
    case MMK = 'MMK';
    case MNT = 'MNT';
    case MXN = 'MXN';
    case MYR = 'MYR';
    case NOK = 'NOK';
    case NZD = 'NZD';
    case OMR = 'OMR';
    case PHP = 'PHP';
    case PKR = 'PKR';
    case PLN = 'PLN';
    case QAR = 'QAR';
    case RON = 'RON';
    case RSD = 'RSD';
    case RUB = 'RUB';
    case SAR = 'SAR';
    case SDG = 'SDG';
    case SEK = 'SEK';
    case SGD = 'SGD';
    case SYP = 'SYP';
    case THB = 'THB';
    case TJS = 'TJS';
    case TMT = 'TMT';
    case TND = 'TND';
    case TRY = 'TRY';
    case UAH = 'UAH';
    case USD = 'USD';
    case UYU = 'UYU';
    case UZS = 'UZS';
    case VES = 'VES';
    case VND = 'VND';
    case XDR = 'XDR';
    case YER = 'YER';
    case ZAR = 'ZAR';

    public function label(): string
    {
        return $this->value;
    }
}
