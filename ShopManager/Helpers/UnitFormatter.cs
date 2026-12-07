namespace ShopManager.Helpers;

public static class UnitFormatter
{
    /// <summary>
    /// Formats stock into both human-readable carton+piece format and total pieces.
    /// Example: 50 pieces with 24 pcs/ctn -> "2 ctn, 2 pcs (50 total)"
    /// </summary>
    public static string FormatStock(int totalPieces, int piecesPerCarton)
    {
        if (piecesPerCarton <= 1)
        {
            return $"{totalPieces} pcs";
        }

        bool isNegative = totalPieces < 0;
        int absPieces = Math.Abs(totalPieces);
        int cartons = absPieces / piecesPerCarton;
        int remainingPieces = absPieces % piecesPerCarton;

        string prefix = isNegative ? "-" : "";

        if (cartons > 0 && remainingPieces > 0)
        {
            return $"{prefix}{cartons} ctn, {remainingPieces} pcs ({totalPieces} total)";
        }
        if (cartons > 0)
        {
            return $"{prefix}{cartons} ctn ({totalPieces} total)";
        }
        return $"{totalPieces} pcs";
    }

    /// <summary>
    /// Converts cartons and loose pieces to base-unit total pieces.
    /// </summary>
    public static int ToBasePieces(int cartons, int loosePieces, int piecesPerCarton)
    {
        int factor = Math.Max(1, piecesPerCarton);
        int ctn = Math.Max(0, cartons);
        int loose = Math.Max(0, loosePieces);
        return (ctn * factor) + loose;
    }
}
