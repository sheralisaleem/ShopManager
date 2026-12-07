using Microsoft.EntityFrameworkCore;

namespace ShopManager.Data;

public class NeonDbContext : AppDbContext
{
    public NeonDbContext(DbContextOptions<NeonDbContext> options) : base(options) { }
}
