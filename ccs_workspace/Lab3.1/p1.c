// TASK 1 : Create a separate header file, named "includes.h" and put all the required headers in the that file
// No built-in library file should be in this code
#include "includes.h"
#include "lcd.h"

int main (void) {
    lcd_init();
    lcd_cursor(1,1);
    lcd_string("TAN-GEE-DIK-HARI");
    lcd_cursor(2, 2);
    lcd_string("ESD-IIT Bombay");
}
