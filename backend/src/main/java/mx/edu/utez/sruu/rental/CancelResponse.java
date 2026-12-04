package mx.edu.utez.sruu.rental;

import java.math.BigDecimal;
import java.util.UUID;

public record CancelResponse(BigDecimal creditAmount, boolean qrInvalidated) {

    static CancelResponse of(BigDecimal creditAmount, boolean qrInvalidated) {
        return new CancelResponse(creditAmount, qrInvalidated);
    }
}
