#ifndef LCD_H_
#define LCD_H_

#include <stdint.h>

// Function declarations for LCD operations
void lcd_portconfig(void);
void lcd_init(void);
void lcd_command(uint32_t cmd);
void lcd_char(char data);
void lcd_string(char *g);
void lcd_cursor(int row, int column);
void lcd_print(int row, int column, uint32_t value, int digits);

#endif /* LCD_H_ */
