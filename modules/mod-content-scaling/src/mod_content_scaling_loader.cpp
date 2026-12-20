/*
 * This file is part of the AzerothCore Project. See AUTHORS file for Copyright information
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT
 * ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
 * FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License for
 * more details.
 *
 * You should have received a copy of the GNU General Public License along
 * with this program. If not, see <http://www.gnu.org/licenses/>.
 */

void AddSC_mod_content_scaling();
void AddSC_mod_content_scaling_revival_haste();

// Loader name is derived by modules/CMakeLists.txt from the directory name ("-" -> "_").
void Addmod_content_scalingScripts()
{
    AddSC_mod_content_scaling();
    AddSC_mod_content_scaling_revival_haste();
}
