namespace ShopManager.Helpers;

public static class NumberToWordsConverter
{
    private static readonly string[] Units = {
        "Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine",
        "Ten", "Eleven", "Twelve", "Thirteen", "Fourteen", "Fifteen", "Sixteen", "Seventeen", "Eighteen", "Nineteen"
    };

    private static readonly string[] Tens = {
        "Zero", "Ten", "Twenty", "Thirty", "Forty", "Fifty", "Sixty", "Seventy", "Eighty", "Ninety"
    };

    /// <summary>
    /// Converts a monetary amount to standard formal words.
    /// Example: 57600 -> "Rupees Fifty-Seven Thousand Six Hundred Only"
    /// </summary>
    public static string ToRupees(decimal amount)
    {
        if (amount == 0m)
        {
            return "Rupees Zero Only";
        }

        bool isNegative = amount < 0m;
        amount = Math.Abs(amount);

        long integerPart = (long)Math.Floor(amount);
        int decimalPart = (int)Math.Round((amount - integerPart) * 100m);

        string words = ConvertIntegerToWords(integerPart);

        string result = isNegative ? "Minus Rupees " + words : "Rupees " + words;

        if (decimalPart > 0)
        {
            result += $" and {ConvertIntegerToWords(decimalPart)} Paisas";
        }

        return result + " Only";
    }

    private static string ConvertIntegerToWords(long number)
    {
        if (number == 0)
            return "Zero";

        if (number < 0)
            return "Minus " + ConvertIntegerToWords(Math.Abs(number));

        string words = "";

        if (number / 1_000_000_000 > 0)
        {
            words += ConvertIntegerToWords(number / 1_000_000_000) + " Billion ";
            number %= 1_000_000_000;
        }

        if (number / 1_000_000 > 0)
        {
            words += ConvertIntegerToWords(number / 1_000_000) + " Million ";
            number %= 1_000_000;
        }

        if (number / 1_000 > 0)
        {
            words += ConvertIntegerToWords(number / 1_000) + " Thousand ";
            number %= 1_000;
        }

        if (number / 100 > 0)
        {
            words += ConvertIntegerToWords(number / 100) + " Hundred ";
            number %= 100;
        }

        if (number > 0)
        {
            if (number < 20)
            {
                words += Units[number];
            }
            else
            {
                words += Tens[number / 10];
                if (number % 10 > 0)
                {
                    words += "-" + Units[number % 10];
                }
            }
        }

        return words.Trim();
    }
}
